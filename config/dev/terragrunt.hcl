include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  env_cfg = read_terragrunt_config("env_config.hcl")
}

inputs = {
  tags = local.env_cfg.locals.tags
}
