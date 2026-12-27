variable "cluster_name" {
  type        = string
  description = "Name of the cluster"
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Private subnets for cluster nodes"
}

variable "nodes_sg_id" {
  type        = string
  description = "Security group attached to all nodes"
}

variable "control_plane_instance_profile" {
  type        = string
  description = "Instance profile name for the control plane"
}

variable "node_instance_profile" {
  type        = string
  description = "Instance profile name for worker nodes"
}

variable "control_plane_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "worker_instance_type" {
  type    = string
  default = "t3.large"
}

variable "worker_count" {
  type    = number
  default = 2
}

variable "k8s_version" {
  type        = string
  description = "Kubernetes minor version. Keep in sync with aws-cloud-controller-manager"
  default     = "1.35"
}

variable "pod_cidr" {
  type        = string
  description = "Pod network CIDR (must not overlap with VPC 10.0.0.0/16 or services 10.96.0.0/12)"
  default     = "192.168.0.0/16"
}

variable "calico_version" {
  type    = string
  default = "v3.33.1"
}

variable "ccm_chart_version" {
  type        = string
  description = "aws-cloud-controller-manager helm chart (0.0.12 = CCM v1.35.0)"
  default     = "0.0.12"
}

variable "allowed_cidr_blocks" {
  type        = string
  description = "CIDR allowed to reach load balancers (EPAM VPN)"
}

variable "traefik_chart_version" {
  type    = string
  default = "43.3.1"
}
