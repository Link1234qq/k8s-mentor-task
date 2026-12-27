resource "aws_security_group" "nodes" {
  name        = "${var.cluster_name}-nodes"
  description = "Security group for the nodes"
  vpc_id      = var.vpc_id

  tags = {
    Name                                        = "${var.cluster_name}-nodes-sg"
    "kubernetes.io/cluster/${var.cluster_name}" = "owned"
  }
}

resource "aws_vpc_security_group_ingress_rule" "nodes_self" {
  security_group_id            = aws_security_group.nodes.id
  ip_protocol                  = "-1"
  referenced_security_group_id = aws_security_group.nodes.id
}

resource "aws_vpc_security_group_egress_rule" "nodes_egress" {
  security_group_id = aws_security_group.nodes.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# NLB (instance targets) health checks come from NLB nodes inside the VPC
resource "aws_vpc_security_group_ingress_rule" "nodeport_healthcheck" {
  security_group_id = aws_security_group.nodes.id
  description       = "NodePort range from VPC (NLB health checks)"
  ip_protocol       = "tcp"
  from_port         = 30000
  to_port           = 32767
  cidr_ipv4         = var.vpc_cidr_block
}

# NLB preserves client IP, so nodes must accept client traffic on NodePorts
resource "aws_vpc_security_group_ingress_rule" "nodeport_clients" {
  security_group_id = aws_security_group.nodes.id
  description       = "NodePort range from allowed clients (EPAM VPN) via NLB"
  ip_protocol       = "tcp"
  from_port         = 30000
  to_port           = 32767
  cidr_ipv4         = var.allowed_cidr_blocks
}
