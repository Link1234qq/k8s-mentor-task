variable "aws_region" {
  type        = string
  description = "AWS region to deploy resources"
}

variable "allowed_cidr_blocks" {
  type        = string
  description = "Allowed CIDR blocks for the security group"
}


variable "cluster_name" {
  type        = string
  description = "Name of the cluster"
}
variable "permissions_boundary_name" {
  type        = string
  description = "IAM permissions boundary required for all roles in this account"
  default     = "eo_role_boundary"
}
