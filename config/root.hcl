locals {
  aws_region = local.default_aws_region
  company_domain = "firegoattech.com"
  company_slug   = "firegoattech"
  company_name   = "Fire Goat Technologies"
  default_aws_region = "us-east-2"
  tags = {
    Terraform    = "True"
    Organization = "${local.company_name}"
  }
}

remote_state {
  backend = "s3"
  generate = {
    path      = "backend.tofu"
    if_exists = "overwrite_terragrunt"
  }
  config = {
    bucket       = "${local.company_slug}-terraform-state"
    key          = "${path_relative_to_include()}/terraform.tfstate"
    region       = local.default_aws_region
    encrypt      = true
    use_lockfile = true
  }
}

# Every unit includes this file, so version pins are generated here. The aws provider block is
# generated per environment (config/<env>/env.hcl), since it carries environment-specific tags.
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
