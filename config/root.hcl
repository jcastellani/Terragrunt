# Comment to force CI build.  Ignore.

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
  company_slug   = "firegoattech"
  company_name   = "Fire Goat Technologies"
  tags = {
    Terraform    = "True"
    Organization = "${local.company_name}"
  }

  # Region for the generated aws provider. Read (not included) from the nearest
  # region_config.hcl; falls back for configs that have none (e.g. global/).
  region = try(
    read_terragrunt_config(find_in_parent_folders("region_config.hcl")).locals.aws_region_name,
    "us-east-2",
  )
}

inputs = {
  tags = local.tags
}

# Every unit includes this file, so provider + version pins are generated here.
generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "${local.region}"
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
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.2"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}
EOF
}
