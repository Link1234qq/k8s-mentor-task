output "nodes_sg_id" {
  description = "ID of the nodes security group"
  value       = aws_security_group.nodes.id
}

output "control_plane_instance_profile" {
  description = "Instance profile name for the control plane"
  value       = aws_iam_instance_profile.control_plane.name
}

output "node_instance_profile" {
  description = "Instance profile name for worker nodes"
  value       = aws_iam_instance_profile.node.name
}

output "control_plane_role_arn" {
  value = aws_iam_role.control_plane.arn
}

output "node_role_arn" {
  value = aws_iam_role.node.arn
}

output "control_plane_role_name" {
  value = aws_iam_role.control_plane.name
}

output "node_role_name" {
  value = aws_iam_role.node.name
}
