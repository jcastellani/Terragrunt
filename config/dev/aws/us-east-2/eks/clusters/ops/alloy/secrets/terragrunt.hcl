include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

include "env" {
  path = find_in_parent_folders("env.hcl")
}

dependency "cluster" {
  config_path = "../../"
}

# The namespace and Secret use the hashicorp/kubernetes provider directly, against the ops cluster.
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
        args        = ["eks", "get-token", "--cluster-name", "${local.cluster_config.locals.cluster_name}", "--region", "${local.region_config.locals.aws_region}", "--output", "json"]
      }
    }
  EOF
}

terraform {
  source = "${get_repo_root()}/modules/aws/k8s-secrets-from-ssm"
}

locals {
  env_config     = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  region_config  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
  cluster_config = read_terragrunt_config(find_in_parent_folders("cluster_config.hcl"))

  ssm_prefix = "/ops/${local.env_config.locals.deployment_environment}/alloy/grafana-cloud"
}

# Grafana Cloud connection details, copied from SSM on apply (the values end up in this unit's
# state). They're all on the stack's page at grafana.com: the Prometheus, Loki and OpenTelemetry
# tiles each give a URL and a user/instance ID. The token is one access policy token with the
# metrics:write, logs:write and traces:write scopes. After changing a parameter in SSM, re-apply
# this unit and restart Alloy (kubectl -n monitoring rollout restart deployment/alloy).
inputs = {
  # Created here rather than by a Helm release, so the Secret exists before the Alloy pod starts
  # (../ and ../../kube-state-metrics depend on this unit).
  namespaces = ["monitoring"]

  secrets = {
    # Every key becomes an environment variable in the Alloy pod (envFrom in ../terragrunt.hcl),
    # which config.alloy reads with sys.env().
    "alloy-grafana-cloud" = {
      namespace = "monitoring"
      data = {
        GRAFANA_CLOUD_PROMETHEUS_URL      = "${local.ssm_prefix}/prometheus-url"
        GRAFANA_CLOUD_PROMETHEUS_USERNAME = "${local.ssm_prefix}/prometheus-username"
        GRAFANA_CLOUD_LOKI_URL            = "${local.ssm_prefix}/loki-url"
        GRAFANA_CLOUD_LOKI_USERNAME       = "${local.ssm_prefix}/loki-username"
        GRAFANA_CLOUD_OTLP_URL            = "${local.ssm_prefix}/otlp-url"
        GRAFANA_CLOUD_OTLP_USERNAME       = "${local.ssm_prefix}/otlp-username"
        GRAFANA_CLOUD_TOKEN               = "${local.ssm_prefix}/token"
      }
    }
  }
}
