include "root" {
  expose         = true
  merge_strategy = "deep"
  path           = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../../../../modules/aws/vpc"
}

locals {
  eks_private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = "1"
  }
  eks_public_subnet_tags = {
    "kubernetes.io/role/elb" = "1"
  }
  env_cfg       = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  local_tags = {
    Name = "main"
  }
  region_config = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  tags          = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.region_config.locals.tags,
    local.local_tags
  )
  vpc_cidr      = "10.0.0.0/16"
  vpc_name      = "main"
}

inputs = {
  aws_region_name = local.region_config.locals.aws_region_name
  cidr            = local.vpc_cidr
  # The below enable EKS nodes to be scheduled on private subnets
  eks_private_subnet_tags = local.eks_private_subnet_tags
  # Same for nodes on public subnets
  eks_public_subnet_tags = local.eks_public_subnet_tags
  name                   = local.vpc_name
  tags                   = local.tags
  transit_gateway_name   = "${local.env_cfg.locals.deployment_environment}/${local.region_config.locals.aws_region_name}"
}
