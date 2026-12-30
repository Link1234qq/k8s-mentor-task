#!/bin/bash
# Common bootstrap for all Kubernetes nodes (control plane + workers)
# Log: /var/log/k8s-bootstrap.log
set -euxo pipefail
exec > >(tee -a /var/log/k8s-bootstrap.log) 2>&1

export HOME=/root
export DEBIAN_FRONTEND=noninteractive
export PATH="$${PATH}:/snap/bin"

# ---------- wait for outbound internet (NAT) ----------
for i in $(seq 1 60); do
  curl -s -m 5 -o /dev/null http://archive.ubuntu.com && break
  echo "Waiting for outbound connectivity ($i/60)..."
  sleep 10
done

# Retry apt downloads on transient network errors
echo 'Acquire::Retries "5";' > /etc/apt/apt.conf.d/80-retries

# ---------- hostname = EC2 private DNS name (required by aws-cloud-controller-manager) ----------
IMDS_TOKEN=$(curl -sX PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
imds() { curl -s -H "X-aws-ec2-metadata-token: $${IMDS_TOKEN}" "http://169.254.169.254/latest/meta-data/$1"; }

NODE_NAME=$(imds local-hostname)
PRIVATE_IP=$(imds local-ipv4)
hostnamectl set-hostname "$${NODE_NAME}"

# ---------- kernel prerequisites ----------
swapoff -a
sed -i '/\sswap\s/d' /etc/fstab

printf "overlay\nbr_netfilter\n" > /etc/modules-load.d/k8s.conf
modprobe overlay
modprobe br_netfilter

printf "net.bridge.bridge-nf-call-iptables = 1\nnet.bridge.bridge-nf-call-ip6tables = 1\nnet.ipv4.ip_forward = 1\n" > /etc/sysctl.d/99-k8s.conf
sysctl --system

# ---------- containerd ----------
apt-get update
apt-get install -y containerd curl gpg
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

# ---------- kubeadm / kubelet / kubectl ----------
mkdir -p /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/v${k8s_version}/deb/Release.key" \
  | gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v${k8s_version}/deb/ /" \
  > /etc/apt/sources.list.d/kubernetes.list
apt-get update
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl

# kubelet defers cloud-specific logic to aws-cloud-controller-manager
echo "KUBELET_EXTRA_ARGS=--cloud-provider=external --node-ip=$${PRIVATE_IP}" > /etc/default/kubelet
systemctl enable kubelet

# ---------- AWS CLI (not in apt on Ubuntu 24.04) ----------
snap wait system seed.loaded
snap install aws-cli --classic
