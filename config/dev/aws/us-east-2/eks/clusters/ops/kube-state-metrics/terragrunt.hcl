include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

include "env" {
  path = find_in_parent_folders("env.hcl")
}

terraform {
  source = "${get_repo_root()}/modules/aws/helm"
}

dependency "cluster" {
  config_path = "../"
}

# ../alloy/secrets creates the monitoring namespace this release goes into.
dependencies {
  paths = ["../alloy/secrets"]
}

# The shared config/dev/aws/terragrunt.hcl is not in this unit's include chain (units only
# include root.hcl), so the helm provider has to be configured here. It authenticates to the
# cluster with an `aws eks get-token` exec credential (--output json: on machines whose AWS CLI
# defaults to text output, get-token would otherwise print something the exec plugin can't parse).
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
          args        = ["eks", "get-token", "--cluster-name", "${dependency.cluster.outputs.cluster_name}", "--region", "${local.region_config.locals.aws_region}", "--output", "json"]
        }
      }
    }
  EOF
}

# Cluster object metrics (pod, deployment and node status) for Alloy to scrape; see ../alloy.
locals {
  chart_name        = "kube-state-metrics"
  chart_repository  = "https://prometheus-community.github.io/helm-charts"
  chart_version     = "9.2.0"
  helm_release_name = local.chart_name
  # Created by ../alloy/secrets; Alloy's config.alloy looks for kube-state-metrics here.
  namespace     = "monitoring"
  region_config = read_terragrunt_config(find_in_parent_folders("region.hcl"))

  # https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-state-metrics
  values = yamlencode({
    resources = {
      requests = {
        cpu    = "10m"
        memory = "64Mi"
      }
      limits = {
        memory = "256Mi"
      }
    }
  })
}

inputs = {
  chart_name                      = local.chart_name
  chart_repository                = local.chart_repository
  chart_version                   = local.chart_version
  cluster_name                    = dependency.cluster.outputs.cluster_name
  create_pod_identity_association = false # only reads the Kubernetes API
  namespace                       = local.namespace
  release_name                    = local.helm_release_name
  values_as_yaml                  = local.values
}
