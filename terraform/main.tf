module "vpc" {
  source       = "./vpc"
  cluster_name = var.cluster_name
}

module "security_groups" {
  source       = "./compute"
  cluster_name = var.cluster_name
  vpc_id       = module.vpc.vpc_id
}
