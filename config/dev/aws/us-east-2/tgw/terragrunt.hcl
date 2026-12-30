include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

include "env" {
  path = find_in_parent_folders("env.hcl")
}

locals {
  aws_asn     = 65001
  env_cfg     = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  region_cfg  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
  description = "Central traffic gateway for ${local.env_cfg.locals.deployment_environment}-${local.region_cfg.locals.aws_region}"
  tags = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.region_cfg.locals.tags,
    { TGW = "True" }
  )
}

terraform {
  source = "${get_repo_root()}/modules/aws/tgw"
}

inputs = {
  amazon_side_asn = local.aws_asn
  description     = local.description
  name            = "${local.env_cfg.locals.deployment_environment}-${local.region_cfg.locals.aws_region}"
  tags            = local.tags

  # Careful here!  The TGW CIDR below cannot overlap any associated networks (VPCs, VPN endpoints, etc.).  We use VPC
  # CIDRs from the 10.0.0.0/8 CIDR block and a client VPN endpoint that uses the 172.16.0.0/22 block for its client
  # connection pool.
  # One other consideration:  Non-AWS VPNs can conflict with AWS VPN. For example, Nord VPN sometimes installs a local
  # DNS resolver at 100.64.0.2.
  transit_gateway_cidr_blocks = ["172.20.0.0/24"]
}
