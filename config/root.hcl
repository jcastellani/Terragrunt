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

