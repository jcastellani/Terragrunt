include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  env_cfg    = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  region_cfg = read_terragrunt_config("region_config.hcl")
}

inputs = {
  domain_name = local.env_cfg.locals.env_domain
  tags        = local.region_cfg.locals.tags
}
