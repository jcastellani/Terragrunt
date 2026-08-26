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
      version = ">= 6.40.0"
    }
  }
}
EOF
}

remote_state {
  backend = "s3"
  generate = {
    path      = "backend.tofu"
    if_exists = "overwrite_terragrunt"
  }
  config = {
    bucket       = "firegoattech-terraform-state"
    key          = "${path_relative_to_include()}/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}

locals {
  company_domain = "firegoattech.com"
  company_slug = "firegoattech"
  company_name = "Fire Goat Technologies"
  tags = {
    Terraform = "True"
    Organization = "${local.company_name}"
  }
}

inputs = {
  tags = local.tags
}

