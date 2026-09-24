include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  aws_asn     = 65001
  env_cfg     = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  region_cfg  = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  description = "Central traffic gateway for ${local.env_cfg.locals.deployment_environment}-${local.region_cfg.locals.aws_region_name}"
  tags = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.region_cfg.locals.tags
  )
}

terraform {
  source = "../../../../../modules/aws/tgw"
}

inputs = {
  amazon_side_asn = local.aws_asn
  description     = local.description
  name            = "${local.env_cfg.locals.deployment_environment}-${local.region_cfg.locals.aws_region_name}"
  tags            = local.tags

  # Careful here!  The CIDR below cannot overlap the TGW CIDR pool.
  # Also, your personal VPN provider (NordVPN in this my case) may install a DNS resolver
  # at (in my case) 100.64.0.2, so don't overlap that either.
  transit_gateway_cidr_blocks = ["172.20.0.0/24"]
}
