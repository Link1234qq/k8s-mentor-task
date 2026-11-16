output "nodes_sg_id" {
  description = "ID of the nodes security group"
  value       = aws_security_group.nodes.id
}