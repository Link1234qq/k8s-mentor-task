variable "cluster_name" {
  type        = string
  description = "Name of the cluster"
}

variable "vpc_id" {
  type        = string
  description = "ID of the VPC"
}

variable "permissions_boundary" {
  type        = string
  description = "ARN of IAM permissions boundary to attach to roles"
}

variable "vpc_cidr_block" {
  type        = string
  description = "VPC CIDR (source of NLB health checks)"
}

variable "allowed_cidr_blocks" {
  type        = string
  description = "Client CIDR allowed to reach NodePorts through NLB (EPAM VPN)"
}
