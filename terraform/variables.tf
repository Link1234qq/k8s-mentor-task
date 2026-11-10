variable "aws_region" {
  type        = string
  description = "AWS region to deploy resources"
}

variable "allowed_cidr_blocks" {
  type        = string
  description = "Allowed CIDR blocks for the security group"
}

variable "aws_profile" {
  type        = string
  description = "AWS profile to use"
}

variable "cluster_name" {
  type        = string
  description = "Name of the cluster"
}