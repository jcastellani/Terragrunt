include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

dependency "vpc" {
  config_path = "../../../vpc/main"
}

terraform {
  source = "../../../../../../../modules/aws/eks"
}

locals {
  aws_cfg     = read_terragrunt_config(find_in_parent_folders("aws_config.hcl"))
  cluster_cfg = read_terragrunt_config("cluster_config.hcl")
  env_cfg     = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  region_cfg  = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  local_tags = {
    ClusterName = local.cluster_cfg.locals.cluster_name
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
  admin_principal_arns   = local.cluster_cfg.locals.cluster_admins
  aws_region             = local.region_cfg.locals.aws_region_name
  cluster_name           = local.cluster_cfg.locals.cluster_name
  endpoint_public_access = local.cluster_cfg.locals.endpoint_public_access
  kubernetes_version     = local.cluster_cfg.locals.kubernetes_version
  subnet_ids             = concat(dependency.vpc.outputs.private_subnet_ids, dependency.vpc.outputs.public_subnet_ids)
  tags                   = local.tags
}
