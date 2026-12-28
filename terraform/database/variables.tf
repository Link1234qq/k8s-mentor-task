variable "cluster_name" {
  type        = string
  description = "Name of the cluster (used as name prefix)"
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Subnets for the DB subnet group"
}

variable "nodes_sg_id" {
  type        = string
  description = "Security group of cluster nodes (only source allowed to reach the DB)"
}

variable "node_role_name" {
  type        = string
  description = "IAM role of worker nodes: gets read access to the DB secret (used by External Secrets Operator)"
}

variable "db_name" {
  type    = string
  default = "petclinic"
}

variable "db_username" {
  type    = string
  default = "petclinic"
}

variable "instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "engine_version" {
  type        = string
  description = "PostgreSQL major version"
  default     = "17"
}

variable "allocated_storage" {
  type    = number
  default = 20
}
