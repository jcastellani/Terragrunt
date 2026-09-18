include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

terraform {
  source = "${get_repo_root()}/modules/aws/eks/external-dns"
}

dependency "cluster" {
  config_path = "../"
}

# The shared config/dev/aws/terragrunt.hcl is not in this unit's include chain (units only
# include root.hcl), so the helm provider has to be configured here. It authenticates to the
# cluster with an `aws eks get-token` exec credential.
generate "helm_provider" {
  path      = "helm_provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-EOF
    provider "helm" {
      kubernetes = {
        host                   = "${dependency.cluster.outputs.cluster_endpoint}"
        cluster_ca_certificate = base64decode("${dependency.cluster.outputs.cluster_certificate_authority_data}")
        exec = {
          api_version = "client.authentication.k8s.io/v1beta1"
          command     = "aws"
          args        = ["eks", "get-token", "--cluster-name", "${dependency.cluster.outputs.cluster_name}", "--region", "${local.region_config.locals.aws_region_name}", "--output", "json"]
        }
      }
    }
  EOF
}

locals {
  create_service_account = true
  domain_filters = [
    include.root.locals.company_domain,
    "${local.env_cfg.locals.deployment_environment}.${include.root.locals.company_domain}"
  ]
  env_cfg       = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  region_config = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
}

inputs = {
  cluster_name           = dependency.cluster.outputs.cluster_name
  create_service_account = local.create_service_account
  domain_filters         = local.domain_filters
  txt_owner_id           = dependency.cluster.outputs.cluster_name
}