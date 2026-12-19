# Settings for the dev environment

locals {
  aws_acct_id = get_aws_account_id()
  deployment_environment = "dev"
  env_domain             = "${local.deployment_environment}.${local.root.locals.company_domain}"
  root = read_terragrunt_config(find_in_parent_folders("root.hcl"))
  tags = {
    Environment = local.deployment_environment
  }

  # Company-wide tags plus this environment's, applied to every taggable resource.
  default_tags = merge(local.root.locals.tags, local.tags)
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "${local.root.locals.aws_region}"
  default_tags {
    tags = ${jsonencode(local.default_tags)}
  }
}
EOF
}
