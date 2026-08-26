include "root" {
  path    = find_in_parent_folders("root.hcl")
  expose  = true
}

locals {
  aws_asn         = "65001"
  env_cfg         = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  region_cfg      = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  description     = "Central traffic gateway for ${local.env_cfg.locals.deployment_environment}/${local.region_cfg.locals.aws_region_name}"
  tgw_name_prefix = local.env_cfg.locals.deployment_environment
  tags            = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.region_cfg.locals.tags
  )
}

terraform {
  source = "../../../../../modules/aws/tgw"
}

inputs = {
  amazon_side_arn          = local.aws_asn
  deployment_environment   = local.env_cfg.locals.deployment_environment
  description              = local.description
  region                   = local.region_cfg.locals.aws_region_name
  tags                     = local.tags
}
