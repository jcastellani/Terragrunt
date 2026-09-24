include "root" {
  expose         = true
  merge_strategy = "deep"
  path           = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../../../../modules/aws/vpc"
}

dependency "tgw" {
  config_path                              = "../../tgw"
  mock_outputs                            = { id = "tgw-mock" }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

locals {
  main_aws_zone_name       = "${local.env_cfg.locals.deployment_environment}.${include.root.locals.company_domain}"
  associated_route53_zones = [local.main_aws_zone_name]
  create_igw               = true
  eks_private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = "1"
  }
  eks_public_subnet_tags = {
    "kubernetes.io/role/elb" = "1"
  }
  env_cfg       = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  region_config  = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  tags = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.region_config.locals.tags,
  )
  vpc_cidr = "10.0.0.0/16"
  vpc_name = "main"
}

inputs = {
  associated_route53_zone_names = local.associated_route53_zones
  aws_region_name               = local.region_config.locals.aws_region_name
  cidr                          = local.vpc_cidr
  create_igw                    = local.create_igw
  default_route53_zone_name     = local.main_aws_zone_name
  enable_nat_gateway            = false
  enable_vpn_gateway            = false
  # The below enable EKS nodes to be scheduled on private subnets
  eks_private_subnet_tags = local.eks_private_subnet_tags
  # Same for nodes on public subnets
  eks_public_subnet_tags       = local.eks_public_subnet_tags
  name                         = local.vpc_name
  primary_vpc_name             = local.vpc_name
  tags                         = local.tags
  transit_gateway_name         = "${local.env_cfg.locals.deployment_environment}-${local.region_config.locals.aws_region_name}"
  transit_gateway_routed_cidrs = ["10.0.0.0/8", "172.16.0.0/22"]
}
