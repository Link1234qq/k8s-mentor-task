data "aws_caller_identity" "current" {}

locals {
  permissions_boundary_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${var.permissions_boundary_name}"
}

module "vpc" {
  source       = "./vpc"
  cluster_name = var.cluster_name
}

module "security" {
  source               = "./security"
  cluster_name         = var.cluster_name
  vpc_id               = module.vpc.vpc_id
  vpc_cidr_block       = module.vpc.vpc_cidr_block
  allowed_cidr_blocks  = var.allowed_cidr_blocks
  permissions_boundary = local.permissions_boundary_arn
}

module "compute" {
  source                         = "./compute"
  cluster_name                   = var.cluster_name
  private_subnet_ids             = module.vpc.private_subnet_ids
  nodes_sg_id                    = module.security.nodes_sg_id
  control_plane_instance_profile = module.security.control_plane_instance_profile
  node_instance_profile          = module.security.node_instance_profile
  allowed_cidr_blocks            = var.allowed_cidr_blocks

  # Nodes are in private subnets: NAT gateway and routes must exist before
  # instances boot, otherwise apt/curl in user_data fail
  depends_on = [module.vpc]
}

module "database" {
  source             = "./database"
  cluster_name       = var.cluster_name
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  nodes_sg_id        = module.security.nodes_sg_id
  node_role_name     = module.security.node_role_name
}
