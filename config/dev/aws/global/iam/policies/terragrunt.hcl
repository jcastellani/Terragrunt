include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

# config/dev/aws/us-east-2/iam/policy/terragrunt.hcl
terraform {
  source = "../../../../../../modules/aws/iam/policy"
}

locals {
  env_config = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  local_tags = {
    IAM = "True"
  }
  tags = merge(
    include.root.locals.tags,
    local.env_config.locals.tags,
    local.local_tags
  )
  policies = {
    "EnvAdmin" = {
      policy = templatefile("${get_terragrunt_dir()}/templates/permission_policy.json.tpl", {
        actions   = ["*"]
        effect    = "Allow"
        resources = ["*"]
      })
    }
    "GlobalS3Reader" = {
      policy = templatefile("${get_terragrunt_dir()}/templates/permission_policy.json.tpl", {
        actions   = ["s3:Get*", "s3:List*"]
        effect    = "Allow"
        resources = ["*"]
      })
    }
    "DenyBilling" = { policy = templatefile("${get_terragrunt_dir()}/templates/permission_policy.json.tpl", {
      actions   = ["billing:*"]
      effect    = "Deny"
      resources = ["*"]
      })
    }
  }
}

inputs = {
  policies = local.policies
  tags     = local.tags
}
