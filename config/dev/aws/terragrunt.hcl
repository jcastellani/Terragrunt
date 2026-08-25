include "root" {
  path = find_in_parent_folders("root.hcl")
  expose = true
}

generate "terraform" {
  path      = "terraform.tofu"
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

generate "providers" {
  path      = "providers.tofu"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider {
    aws = {
      region = "us-east-2"
      source = "hashicorp/aws"
      version = ">= 6.40.0"
    }
  }
}
EOF
}
