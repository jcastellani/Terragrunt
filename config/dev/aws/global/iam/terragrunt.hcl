include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

# Do NOT delete, it pulls in the TF provider
include "env" {
  path = find_in_parent_folders("env.hcl")
}
