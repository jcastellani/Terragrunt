include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  aws_region_name = "us-east-2"
  env_cfg         = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  local_tags = {
    Region = local.aws_region_name
  }
  tags = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.local_tags
  )
}
