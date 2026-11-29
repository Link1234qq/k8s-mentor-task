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
