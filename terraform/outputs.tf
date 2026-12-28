output "vpc_id" {
  value = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  value = module.vpc.vpc_cidr_block
}

output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}

output "nat_public_ips" {
  value = module.vpc.nat_public_ips
}

output "nodes_sg_id" {
  description = "ID of the nodes security group"
  value       = module.security.nodes_sg_id
}

output "control_plane_id" {
  description = "Use: aws ssm start-session --target <id>"
  value       = module.compute.control_plane_id
}

output "control_plane_private_ip" {
  value = module.compute.control_plane_private_ip
}

output "worker_ids" {
  value = module.compute.worker_ids
}

output "aws_region" {
  value = var.aws_region
}

output "allowed_cidr_blocks" {
  value = var.allowed_cidr_blocks
}

output "db_jdbc_url" {
  value = module.database.jdbc_url
}

output "db_username" {
  value = module.database.username
}

output "db_secret_arn" {
  value = module.database.secret_arn
}
