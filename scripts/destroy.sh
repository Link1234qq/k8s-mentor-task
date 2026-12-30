#!/usr/bin/env bash
# Safe teardown:
#   1. remove k8s LoadBalancer services via SSM (their NLBs are created by the cloud controller,
#      Terraform does not know about them and VPC deletion would hang)
#   2. force-delete any load balancers still left in the VPC
#   3. terraform destroy
#
# Usage: scripts/destroy.sh
set -euo pipefail
source "$(dirname "$0")/lib.sh"

CP_ID="$(tf_out control_plane_id)"
VPC_ID="$(tf_out vpc_id)"
export AWS_REGION="$(tf_out aws_region)"

if [ -z "$VPC_ID" ]; then
  echo "No vpc_id in Terraform outputs - nothing deployed?"
  exit 0
fi

# ---------- 1. remove LoadBalancer services from the cluster ----------
if [ -n "$CP_ID" ] && ssm_online "$CP_ID"; then
  log "Removing LoadBalancer services from the cluster"
  ssm_run "$CP_ID" '
export KUBECONFIG=/etc/kubernetes/admin.conf
helm uninstall petclinic -n petclinic --wait 2>/dev/null || true
helm uninstall traefik -n traefik --wait 2>/dev/null || true
kubectl get svc -A -o jsonpath="{range .items[?(@.spec.type==\"LoadBalancer\")]}{.metadata.namespace} {.metadata.name}{\"\n\"}{end}" \
  | while read -r ns name; do [ -n "$name" ] && kubectl delete svc -n "$ns" "$name"; done
echo "LoadBalancer services left:"; kubectl get svc -A | grep LoadBalancer || echo "none"
' || echo "WARNING: cluster cleanup via SSM failed, will force-delete load balancers in AWS"
else
  echo "Control plane not reachable via SSM - will force-delete load balancers in AWS"
fi

# ---------- 2. wait for / force-delete load balancers in the VPC ----------
list_nlb() { aws elbv2 describe-load-balancers --query "LoadBalancers[?VpcId=='$VPC_ID'].LoadBalancerArn" --output text; }
list_clb() { aws elb describe-load-balancers --query "LoadBalancerDescriptions[?VPCId=='$VPC_ID'].LoadBalancerName" --output text; }

log "Waiting for load balancers in $VPC_ID to be deleted..."
for i in $(seq 1 18); do
  NLB="$(list_nlb)"; CLB="$(list_clb)"
  [ -z "$NLB$CLB" ] && { echo "No load balancers left"; break; }
  echo "  still present ($i/18)"; sleep 10
done

NLB="$(list_nlb)"; CLB="$(list_clb)"
if [ -n "$NLB$CLB" ]; then
  log "Force-deleting leftover load balancers"
  for arn in $NLB; do aws elbv2 delete-load-balancer --load-balancer-arn "$arn"; done
  for name in $CLB; do aws elb delete-load-balancer --load-balancer-name "$name"; done
  sleep 30
fi

for tg in $(aws elbv2 describe-target-groups --query "TargetGroups[?VpcId=='$VPC_ID'].TargetGroupArn" --output text); do
  aws elbv2 delete-target-group --target-group-arn "$tg" || true
done
for sg in $(aws ec2 describe-security-groups --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=k8s-*" \
            --query "SecurityGroups[].GroupId" --output text); do
  for i in 1 2 3 4 5 6; do aws ec2 delete-security-group --group-id "$sg" 2>/dev/null && break; sleep 10; done
done

# ---------- 3. terraform destroy ----------
log "Terraform destroy"
terraform -chdir="$TF_DIR" destroy -input=false -auto-approve
log "Done"
