include "root" {
  path = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  region_cfg = read_terragrunt_config("region_config.hcl")
}

inputs = {
  tags = local.region_cfg.locals.tags
}
