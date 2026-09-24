include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

dependency "cluster" {
  config_path = "../../"
  mock_outputs = {
    cluster_endpoint                   = "mock-cluster-output"
    cluster_certificate_authority_data = "mock-cert-data"
  }
}

dependencies {
  paths = ["../crds"]
}

# The kubernetes_manifest resources (ClusterSecretStore/ExternalSecret) use the hashicorp/kubernetes
# provider directly -- it's separate from the "kubernetes" block nested inside the helm provider
# above, so it needs its own provider block against the same cluster.
generate "kubernetes_provider" {
  path      = "kubernetes_provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-EOF
    provider "kubernetes" {
      host                   = "${dependency.cluster.outputs.cluster_endpoint}"
      cluster_ca_certificate = base64decode("${dependency.cluster.outputs.cluster_certificate_authority_data}")
      exec {
        api_version = "client.authentication.k8s.io/v1beta1"
        command     = "aws"
        args        = ["eks", "get-token", "--cluster-name", "${local.cluster_config.locals.cluster_name}", "--region", "${local.region_config.locals.aws_region_name}", "--output", "json"]
      }
    }
  EOF
}

terraform {
  source = "${get_repo_root()}/modules/aws/external-secrets/secrets"
}


locals {
  # Values from parent units
  aws_config     = read_terragrunt_config(find_in_parent_folders("aws_config.hcl"))
  env_config     = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  region_config  = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  cluster_config = read_terragrunt_config(find_in_parent_folders("cluster_config.hcl"))

  tags = merge(
    include.root.locals.tags,
    local.env_config.locals.tags,
    local.aws_config.locals.tags,
    local.region_config.locals.tags,
    local.cluster_config.locals.tags,
    { helm = "True" }
  )

  cluster_secret_stores = [
    {
      name   = "aws-ssm"
      region = local.region_config.locals.aws_region_name
    }
  ]
}

inputs = {
  cluster_secret_stores = local.cluster_secret_stores
  secret_stores         = []
  external_secrets      = []
}
