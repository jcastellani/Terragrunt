include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

terraform {
  source = "${get_repo_root()}/modules/aws/external-secrets/crds"
}

dependency "cluster" {
  config_path = "../../"
  mock_outputs = {
    cluster_endpoint                   = "mock-cluster-output"
    cluster_certificate_authority_data = "mock-cert-data"
  }
}

# This unit's module (modules/aws/external-secrets/crds) uses a helm_release resource, which
# needs the helm provider configured -- it doesn't share the parent unit's include chain, so
# it isn't generated automatically.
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
          args        = ["eks", "get-token", "--cluster-name", "${local.cluster_config.locals.cluster_name}", "--region", "${local.region_config.locals.aws_region_name}", "--output", "json"]
        }
      }
    }
  EOF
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

locals {
  # Helm chart properties (not for the K8S objects the chart creates)
  chart_name                      = "external-secrets"
  chart_repository                = "https://charts.external-secrets.io"
  chart_version                   = "v2.11.0"
  create_namespace                = true
  create_pod_identity_association = true
  helm_release_name               = local.chart_name
  namespace                       = local.helm_release_name

  # Values from parent units
  aws_config     = read_terragrunt_config(find_in_parent_folders("aws_config.hcl"))
  env_config     = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  region_config  = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  cluster_config = read_terragrunt_config(find_in_parent_folders("cluster_config.hcl"))

  # Values for setting up pod identity association
  cluster_name           = local.cluster_config.locals.cluster_name
  deployment_environment = local.env_config.locals.deployment_environment
  pod_identity_policies = [
    {
      effect = "Allow"
      actions = [
        "ssm:GetParameter",
        "ssm:GetParameters",
        "ssm:GetParametersByPath",
      ]
      resources = ["arn:aws:ssm:${local.region_config.locals.aws_region_name}:${get_aws_account_id()}:parameter/ops/${local.deployment_environment}/*"]
    }
  ]
  # Careful.  Watch name component delimiter in local.helm_release_name (e.g. "_" vs. "-")
  pod_identity_role_name                        = join("", [for word in split("-", local.helm_release_name) : title(word)])
  pod_identity_association_service_account_name = local.helm_release_name
  service_account_name                          = local.helm_release_name

  tags = merge(
    include.root.locals.tags,
    local.env_config.locals.tags,
    local.aws_config.locals.tags,
    local.region_config.locals.tags,
    local.cluster_config.locals.tags,
    { helm = "True" }
  )

  # These are passed through to the Helm chart
  chart_values = {
    installCRDs = true
  }
}

inputs = {
  chart_name             = local.chart_name
  chart_repository       = local.chart_repository
  chart_values           = local.chart_values
  chart_version          = local.chart_version
  cluster_name           = local.cluster_name
  create_namespace       = local.create_namespace
  helm_release_name      = local.helm_release_name
  namespace              = local.namespace
  pod_identity_policies  = local.pod_identity_policies
  pod_identity_role_name = local.pod_identity_role_name
  service_account_name   = local.service_account_name
  tags                   = local.tags
}
