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
