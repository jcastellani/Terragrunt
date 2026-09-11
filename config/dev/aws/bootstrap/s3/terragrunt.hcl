include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

# This module creates the state bucket itself, so it can't back its own
# state with it. Override the inherited s3 remote_state with local state.
remote_state {
  backend = "local"
  generate = {
    path      = "backend.tofu"
    if_exists = "overwrite_terragrunt"
  }
  config = {
    path = "${get_terragrunt_dir()}/terraform.tfstate"
  }
}
