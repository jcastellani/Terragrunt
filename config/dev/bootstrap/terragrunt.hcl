include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

include "env" {
  path = find_in_parent_folders("env.hcl")
}

# This unit creates the state bucket and the Terraform role everything else uses, so it can't keep
# its own state in that bucket. Override the inherited s3 remote_state with local state.
# The state file is gitignored (*.tfstate): keep a backup of it somewhere safe.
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
