include "root" {
  expose         = true
  merge_strategy = "deep"
  path           = find_in_parent_folders("root.hcl")
}

include "env" {
  path = find_in_parent_folders("env.hcl")
}

terraform {
  source = "${get_repo_root()}/modules/aws/vpc"
}

dependency "tgw" {
  config_path                             = "../../tgw"
  mock_outputs                            = { id = "tgw-mock" }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

locals {
  associated_route53_zones = [local.main_aws_zone_name]
  create_igw               = true
  eks_private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = "1"
  }
  eks_public_subnet_tags = {
    "kubernetes.io/role/elb" = "1"
  }
  env_cfg = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  # Everything TGW-reachable (all VPCs) plus the Client VPN endpoint pool.
  internal_cidrs         = ["10.0.0.0/8", "172.16.0.0/22"]
  is_primary_vpc_for_env = true
  region_config          = read_terragrunt_config(find_in_parent_folders("region.hcl"))
  tags = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.region_config.locals.tags,
    { VPC = "True" }
  )
  main_aws_zone_name = "${local.env_cfg.locals.deployment_environment}.${include.root.locals.company_domain}"
  vpc_cidr           = "10.0.0.0/16"
  vpc_name           = "main"
}

inputs = {
  associated_route53_zone_names = local.associated_route53_zones
  cidr                          = local.vpc_cidr
  create_igw                    = local.create_igw
  default_route53_zone_name     = local.main_aws_zone_name
  enable_nat_gateway            = false
  enable_vpn_gateway            = false
  # TGW-attached Client VPN clients can't reach any VPC's VPC+2 resolver, so this VPC hosts the
  # inbound endpoint they use (see client-vpn's dns_servers).
  inbound_resolver_allowed_cidrs = ["172.16.0.0/22"]
  # The below enable EKS nodes to be scheduled on private subnets
  eks_private_subnet_tags = local.eks_private_subnet_tags
  # Same for nodes on public subnets
  eks_public_subnet_tags       = local.eks_public_subnet_tags
  is_primary_vpc_for_env       = local.is_primary_vpc_for_env
  name                         = local.vpc_name
  tags                         = local.tags
  tgw_id                       = dependency.tgw.outputs.id
  internal_cidrs               = local.internal_cidrs
  transit_gateway_routed_cidrs = local.internal_cidrs
}
