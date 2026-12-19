include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  default_tags = merge(include.root.locals.tags,
                       local.env_cfg.locals.tags,
                       local.region_cfg.locals.tags)
  env_cfg    = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  region_cfg = read_terragrunt_config("region.hcl")
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "${local.region_cfg.locals.aws_region}"
  default_tags {
    tags = ${jsonencode(local.default_tags)}
  }
}
EOF
}
