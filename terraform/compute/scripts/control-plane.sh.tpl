
# =====================  CONTROL PLANE  =====================

# ---------- kubeadm init ----------
cat > /etc/kubeadm.yaml <<KUBEADM
apiVersion: kubeadm.k8s.io/v1beta4
kind: InitConfiguration
localAPIEndpoint:
  advertiseAddress: $${PRIVATE_IP}
nodeRegistration:
  name: $${NODE_NAME}
---
apiVersion: kubeadm.k8s.io/v1beta4
kind: ClusterConfiguration
clusterName: ${cluster_name}
kubernetesVersion: $(kubeadm version -o short)
controlPlaneEndpoint: $${PRIVATE_IP}:6443
networking:
  podSubnet: ${pod_cidr}
apiServer:
  certSANs: [127.0.0.1, localhost, $${PRIVATE_IP}, $${NODE_NAME}]
KUBEADM

kubeadm init --config /etc/kubeadm.yaml

export KUBECONFIG=/etc/kubernetes/admin.conf
mkdir -p /root/.kube /home/ubuntu/.kube
cp /etc/kubernetes/admin.conf /root/.kube/config
cp /etc/kubernetes/admin.conf /home/ubuntu/.kube/config
chown -R ubuntu:ubuntu /home/ubuntu/.kube

# ---------- publish join command for workers ----------
JOIN_CMD=$(kubeadm token create --ttl 0 --print-join-command)
aws ssm put-parameter \
  --name "${join_param_name}" \
  --type SecureString \
  --value "$${JOIN_CMD}" \
  --overwrite \
  --region ${region}

# ---------- CNI: Calico (tigera operator) ----------
kubectl create -f "https://raw.githubusercontent.com/projectcalico/calico/${calico_version}/manifests/operator-crds.yaml"
kubectl create -f "https://raw.githubusercontent.com/projectcalico/calico/${calico_version}/manifests/tigera-operator.yaml"
kubectl wait --for=condition=established --timeout=180s crd/installations.operator.tigera.io

# VXLAN everywhere: some nodes share a subnet and EC2 source/dest check stays enabled
cat > /root/calico.yaml <<CALICO
apiVersion: operator.tigera.io/v1
kind: Installation
metadata:
  name: default
spec:
  calicoNetwork:
    ipPools:
      - name: default-ipv4-ippool
        cidr: ${pod_cidr}
        blockSize: 26
        encapsulation: VXLAN
        natOutgoing: Enabled
        nodeSelector: all()
CALICO
kubectl apply -f /root/calico.yaml

# ---------- aws-cloud-controller-manager ----------
snap install helm --classic
helm repo add aws-ccm https://kubernetes.github.io/cloud-provider-aws
helm repo update
helm upgrade --install aws-cloud-controller-manager aws-ccm/aws-cloud-controller-manager \
  --namespace kube-system \
  --version ${ccm_chart_version} \
  --set 'args={--v=2,--cloud-provider=aws,--configure-cloud-routes=false}'

# ---------- wait for workers ----------
# LoadBalancer services must be created after workers are Ready and initialized by CCM
# (providerID set), otherwise the NLB may get no/partial targets
echo "Waiting for ${worker_count} worker(s) to join and get initialized..."
for i in $(seq 1 90); do
  READY=$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' --no-headers 2>/dev/null | awk '$2=="Ready"' | wc -l || true)
  INITIALIZED=$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o jsonpath='{range .items[*]}{.spec.providerID}{"\n"}{end}' 2>/dev/null | grep -c '^aws://' || true)
  if [ "$${READY}" -ge ${worker_count} ] && [ "$${INITIALIZED}" -ge ${worker_count} ]; then
    echo "Workers ready: $${READY}, initialized: $${INITIALIZED}"
    break
  fi
  echo "Workers ready: $${READY}/${worker_count}, initialized: $${INITIALIZED}/${worker_count} ($i/90)"
  sleep 10
done

# ---------- Ingress controller: Traefik (task item 4) ----------
# NLB annotation must be set at creation; only allowed CIDR (EPAM VPN) can reach it
helm repo add traefik https://traefik.github.io/charts
helm repo update
helm upgrade --install traefik traefik/traefik \
  --namespace traefik --create-namespace \
  --version ${traefik_chart_version} \
  --set 'service.annotations.service\.beta\.kubernetes\.io/aws-load-balancer-type=nlb' \
  --set 'service.spec.loadBalancerSourceRanges={${allowed_cidr_blocks}}' \
  --set ingressClass.enabled=true \
  --set ingressClass.isDefaultClass=true


echo "=== Control plane bootstrap finished ==="
