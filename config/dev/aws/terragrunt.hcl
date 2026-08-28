include "root" {
  path = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  aws_cfg = read_terragrunt_config(find_in_parent_folders("aws_config.hcl"))
}

inputs = {
  tags = local.aws_cfg.locals.tags
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "us-east-2"
}
EOF
}

generate "versions" {
  path      = "versions.tofu"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.62.0"
    }
  }
}
EOF
}

