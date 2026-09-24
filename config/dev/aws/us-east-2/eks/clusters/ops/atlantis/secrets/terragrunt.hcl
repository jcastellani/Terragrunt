include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

dependency "cluster" {
  config_path = "../../"
}

dependencies {
  paths = ["../../external-secrets/crds"]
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

  cluster_secret_stores = []
  secret_stores = [
    {
      name      = "atlantis"
      namespace = "atlantis"
      # Created here rather than by the Helm release, so the atlantis-vcs Secret exists before the
      # Atlantis pod starts (the parent unit depends on this one).
      create_namespace = true
      provider_name    = "aws"
      provider_service = "ParameterStore"
      provider_region  = local.region_config.locals.aws_region_name
  }]

  # The GitHub credentials Atlantis reads via the chart's vcsSecretName. The chart expects exactly
  # these key names in the Secret.
  external_secrets = [
    {
      name               = "atlantis-vcs"
      namespace          = "atlantis"
      refresh_interval   = "5m"
      secret_store_name  = "atlantis"
      secret_store_kind  = "SecretStore"
      secret_target_name = "atlantis-vcs" # must match vcsSecretName in the parent unit's chart values
      secret_values = [
        {
          # GitHub App private key; the chart mounts this key as /var/github-app/key.pem
          secret_key = "key.pem"
          remote_ref = {
            key = "/ops/${local.env_config.locals.deployment_environment}/atlantis/github-app-key"
          }
        },
        {
          secret_key = "github_secret"
          remote_ref = {
            key = "/ops/${local.env_config.locals.deployment_environment}/atlantis/github-webhook-secret"
          }
        }
      ]
    },
    # Web UI login, read via the chart's basicAuthSecretName. /events (GitHub webhooks) and
    # /healthz stay open; Atlantis exempts them from basic auth.
    {
      name               = "atlantis-basic-auth"
      namespace          = "atlantis"
      refresh_interval   = "5m"
      secret_store_name  = "atlantis"
      secret_store_kind  = "SecretStore"
      secret_target_name = "atlantis-basic-auth" # must match basicAuthSecretName in the parent unit's chart values
      secret_values = [
        {
          secret_key = "username"
          remote_ref = {
            key = "/ops/${local.env_config.locals.deployment_environment}/atlantis/basic-auth-username"
          }
        },
        {
          secret_key = "password"
          remote_ref = {
            key = "/ops/${local.env_config.locals.deployment_environment}/atlantis/basic-auth-password"
          }
        }
      ]
  }]
}

inputs = {
  cluster_secret_stores = local.cluster_secret_stores
  secret_stores         = local.secret_stores
  external_secrets      = local.external_secrets
}
