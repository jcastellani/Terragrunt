include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

include "env" {
  path = find_in_parent_folders("env.hcl")
}

locals {
  aws_account_id = get_aws_account_id()
  mutable_tags   = ["latest", "main", "development", "test"]
}

terraform {
  source = "${get_repo_root()}/modules/aws/ecr"
}

# The custom Atlantis image (eks/clusters/ops/atlantis/Dockerfile), pulled by the ops cluster's
# nodes; the image tag is pinned in that unit's chart values.
inputs = {
  repositories = {
    "fgt/atlantis" = {
      mutable_tags = local.mutable_tags
      read_write_arns = [
        "arn:aws:iam::${local.aws_account_id}:role/Terraform",
      ]
    }
  }
}
