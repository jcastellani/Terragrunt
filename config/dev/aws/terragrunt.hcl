include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  aws_cfg = read_terragrunt_config(find_in_parent_folders("aws_config.hcl"))
}

inputs = {
  tags = local.aws_cfg.locals.tags
}

