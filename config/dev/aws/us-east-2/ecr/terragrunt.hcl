include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  repositories = ["simple-api"]
}

terraform {
  source = "../../../../../modules/aws/ecr"
}

inputs = {
  repositories = local.repositories
}
