include "root" {
  path = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  deployment_environment = "dev"
  tags = {
    Environment = local.deployment_environment
  }
}

inputs = {
  tags = local.tags
}