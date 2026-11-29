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
