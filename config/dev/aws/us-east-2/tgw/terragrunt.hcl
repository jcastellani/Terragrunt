include "root" {
  path = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  env_cfg = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  region_cfg = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  tags = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.region_cfg.locals.tags
  )
}

inputs = {
  tags = local.tags
}
