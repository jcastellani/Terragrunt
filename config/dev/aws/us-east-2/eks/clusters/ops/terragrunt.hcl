include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

terraform {
  source = "../../../../../../../modules/aws/eks"
}

dependency "vpc" {
  config_path = "../../../vpc/main/"
}


locals {
  cluster_name       = "ops"
  kubernetes_version = "1.36"
  env_cfg            = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  aws_cfg            = read_terragrunt_config(find_in_parent_folders("aws_config.hcl"))
  region_cfg         = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  local_tags = {
    ClusterName = local.cluster_name
    EKS         = "True"
  }
  tags = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.aws_cfg.locals.tags,
    local.region_cfg.locals.tags,
    local.local_tags
  )
}

inputs = {
  aws_region         = local.region_cfg.locals.aws_region_name
  cluster_name       = local.cluster_name
  kubernetes_version = local.kubernetes_version
  subnet_ids         = concat(dependency.vpc.outputs.private_subnet_ids, dependency.vpc.outputs.public_subnet_ids)
  tags               = local.tags
}
