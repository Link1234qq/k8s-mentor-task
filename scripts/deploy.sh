#!/usr/bin/env bash
# Full deployment:
#   1. Terraform: VPC, IAM, RDS + Secrets Manager, EC2. The control plane bootstrap (user_data)
#      brings up kubeadm, Calico, cloud controller and Traefik.
#   2. Via SSM Run Command on the control plane:
#      local-path storage -> helmfile (External Secrets, kube-prometheus-stack) -> Petclinic (Helm, RDS)
#
# The control plane clones the repo, so push your changes first.
#
# Usage:   scripts/deploy.sh [--skip-terraform]
# Env:     REPO_URL (default: origin as https), BRANCH (default: current branch)
set -euo pipefail
source "$(dirname "$0")/lib.sh"

SKIP_TF=false
[ "${1:-}" = "--skip-terraform" ] && SKIP_TF=true

REPO_URL="${REPO_URL:-$(git -C "$ROOT" remote get-url origin | sed -E 's#^git@github.com:#https://github.com/#')}"
BRANCH="${BRANCH:-$(git -C "$ROOT" rev-parse --abbrev-ref HEAD)}"
HELMFILE_VERSION="${HELMFILE_VERSION:-1.9.0}"
LOCAL_PATH_VERSION="${LOCAL_PATH_VERSION:-v0.0.39}"

# ---------- 1. infrastructure + cluster ----------
if [ "$SKIP_TF" = false ]; then
  log "Terraform apply"
  terraform -chdir="$TF_DIR" init -input=false
  terraform -chdir="$TF_DIR" apply -input=false -auto-approve
fi

CP_ID="$(tf_out control_plane_id)"
export AWS_REGION="$(tf_out aws_region)"
ALLOWED_CIDR="$(tf_out allowed_cidr_blocks)"
DB_JDBC_URL="$(tf_out db_jdbc_url)"
DB_USERNAME="$(tf_out db_username)"
DB_SECRET_ARN="$(tf_out db_secret_arn)"
[ -n "$CP_ID" ] || { echo "control_plane_id output is empty - is the infrastructure deployed?"; exit 1; }
log "Control plane: $CP_ID ($AWS_REGION), deploying branch '$BRANCH' from $REPO_URL"

# ---------- 2. wait for cluster bootstrap ----------
log "Waiting for control plane to register in SSM..."
for i in $(seq 1 60); do ssm_online "$CP_ID" && break; sleep 10; done
ssm_online "$CP_ID" || { echo "Control plane is not online in SSM"; exit 1; }
ssm_run "$CP_ID" 'true' >/dev/null || { echo "SSM Run Command does not work - see error above"; exit 1; }

log "Waiting for cluster bootstrap to finish (fresh cluster: ~10-15 min)..."
for i in $(seq 1 90); do
  if ssm_run "$CP_ID" 'grep -q "Control plane bootstrap finished" /var/log/k8s-bootstrap.log' >/dev/null 2>&1; then
    echo "Bootstrap finished"; break
  fi
  echo "  $(ssm_run "$CP_ID" 'tail -1 /var/log/k8s-bootstrap.log | cut -c1-120' 2>/dev/null || echo 'no log yet') ($i/90)"
  sleep 20
done

# ---------- 3. platform add-ons (helmfile) ----------
log "Installing platform add-ons: storage, External Secrets, monitoring (helmfile)"
ssm_run "$CP_ID" "
export KUBECONFIG=/etc/kubernetes/admin.conf

# repo with charts and platform values
rm -rf /opt/k8s-mentor-task
git clone --depth 1 -b '$BRANCH' '$REPO_URL' /opt/k8s-mentor-task

# helmfile binary
if ! command -v helmfile >/dev/null; then
  curl -sSL https://github.com/helmfile/helmfile/releases/download/v$HELMFILE_VERSION/helmfile_${HELMFILE_VERSION}_linux_amd64.tar.gz \
    | tar xz -C /usr/local/bin helmfile
fi

# StorageClass for PVCs (Prometheus, Grafana, Loki): local disk of the node
kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/$LOCAL_PATH_VERSION/deploy/local-path-storage.yaml
kubectl patch storageclass local-path -p '{\"metadata\":{\"annotations\":{\"storageclass.kubernetes.io/is-default-class\":\"true\"}}}'

# Grafana admin password: random, generated once, kept in a Secret
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
kubectl get secret grafana-admin -n monitoring >/dev/null 2>&1 || \
  kubectl create secret generic grafana-admin -n monitoring \
    --from-literal=admin-user=admin \
    --from-literal=admin-password=\"\$(openssl rand -base64 18)\"

helmfile -f /opt/k8s-mentor-task/platform/helmfile.yaml.gotmpl sync

# External Secrets -> AWS Secrets Manager, credentials from the node instance profile (no IRSA)
cat <<STORE | kubectl apply -f -
apiVersion: external-secrets.io/v1
kind: ClusterSecretStore
metadata:
  name: aws-secrets-manager
spec:
  provider:
    aws:
      service: SecretsManager
      region: $AWS_REGION
STORE
kubectl get pods -n monitoring
"

# ---------- 4. Petclinic via Helm ----------
log "Deploying Petclinic with PostgreSQL (RDS) via Helm"
ssm_run "$CP_ID" "
export KUBECONFIG=/etc/kubernetes/admin.conf
helm upgrade --install petclinic /opt/k8s-mentor-task/charts/petclinic \
  --namespace petclinic --create-namespace \
  --set 'loadBalancer.sourceRanges={$ALLOWED_CIDR}' \
  --set database.enabled=true \
  --set 'database.url=$DB_JDBC_URL' \
  --set 'database.username=$DB_USERNAME' \
  --set database.externalSecret.enabled=true \
  --set 'database.externalSecret.remoteKey=$DB_SECRET_ARN' \
  --set database.externalSecret.property=password \
  --wait --timeout 10m
kubectl get externalsecret -n petclinic
kubectl get pods,svc,ingress -n petclinic
"

# ---------- 5. endpoints ----------
log "Endpoints (reachable from $ALLOWED_CIDR; NLB targets need ~2-3 min to become healthy)"
ssm_run "$CP_ID" "
export KUBECONFIG=/etc/kubernetes/admin.conf
TRAEFIK=\$(kubectl get svc traefik -n traefik -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
echo \"Petclinic NLB : http://\$(kubectl get svc petclinic-lb -n petclinic -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')\"
echo \"Via Traefik   : http://\$TRAEFIK/\"
echo \"Grafana       : http://\$TRAEFIK/grafana/  (user: admin)\"
echo \"Grafana password: sudo kubectl get secret grafana-admin -n monitoring -o jsonpath='{.data.admin-password}' | base64 -d\"
"
