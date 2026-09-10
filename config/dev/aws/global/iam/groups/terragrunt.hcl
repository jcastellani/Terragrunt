include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../../../../modules/aws/iam/group"
}

# customer-managed policies (DenyBilling, GlobalS3Reader) are created by the
# sibling policies unit and must exist before data.aws_iam_policy can resolve them
dependency "policies" {
  config_path = "../policies"

  mock_outputs = {
    policy_arns = {}
  }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

locals {
  groups = {
    "Admins" = {
      managed_policy_names = ["AdministratorAccess"]
    }
    "AdminsWithoutBilling" = {
      managed_policy_names = ["AdministratorAccess", "DenyBilling"]
    }
    "GlobalS3Readers" = {
      managed_policy_names = ["GlobalS3Reader"]
    }
  }
}

inputs = {
  groups = local.groups
}
