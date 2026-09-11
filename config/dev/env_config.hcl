include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  env_domain             = "${local.deployment_environment}.${include.root.locals.company_domain}"
  deployment_environment = "dev"
  tags = {
    Environment = local.deployment_environment
  }
}
