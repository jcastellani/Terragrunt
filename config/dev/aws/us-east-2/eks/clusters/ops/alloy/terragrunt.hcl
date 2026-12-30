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

# ./secrets creates the monitoring namespace and the Grafana Cloud Secret the pod reads, so it has to
# be applied first. kube-state-metrics is only for ordering under `run --all`: Alloy discovers it
# and picks it up whenever it appears.
dependencies {
  paths = ["./secrets", "../kube-state-metrics"]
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

locals {
  chart_name        = "alloy"
  chart_repository  = "https://grafana.github.io/helm-charts"
  chart_version     = "1.17.0"
  helm_release_name = local.chart_name
  cluster_config    = read_terragrunt_config(find_in_parent_folders("cluster_config.hcl"))
  # Created by ./secrets; shared with ../kube-state-metrics, which config.alloy expects to find here.
  namespace     = "monitoring"
  region_config = read_terragrunt_config(find_in_parent_folders("region.hcl"))

  # Grafana Alloy chart values: https://github.com/grafana/alloy/tree/main/operations/helm/charts/alloy
  values = yamlencode({
    alloy = {
      # What Alloy collects and where it goes; see the comments in config.alloy.
      configMap = {
        create  = true
        content = file("${get_terragrunt_dir()}/config.alloy")
      }
      # The Grafana Cloud URLs, user IDs and token, one environment variable per key of the
      # Secret from ./secrets. Alloy reads them once at start-up, so restart it after they change.
      envFrom = [
        { secretRef = { name = "alloy-grafana-cloud" } },
      ]
      # Added to everything Alloy sends as the `cluster` label.
      extraEnv = [
        { name = "CLUSTER_NAME", value = local.cluster_config.locals.cluster_name },
      ]
      # OTLP receivers from config.alloy, published on the alloy Service (alloy.monitoring.svc).
      extraPorts = [
        { name = "otlp-grpc", port = 4317, targetPort = 4317, protocol = "TCP", appProtocol = "grpc" },
        { name = "otlp-http", port = 4318, targetPort = 4318, protocol = "TCP" },
      ]
      # Tailing every pod's logs through the API holds a stream per container, so memory grows with
      # the cluster; raise these if the pod gets OOM-killed. No CPU limit, as for Atlantis.
      resources = {
        requests = {
          cpu    = "100m"
          memory = "256Mi"
        }
        limits = {
          memory = "512Mi"
        }
      }
    }
    # One replica for the whole cluster (the chart's default is a DaemonSet). A DaemonSet would
    # collect events and kube-state-metrics once per node, duplicating them; to scale out, switch to
    # a StatefulSet with alloy.clustering.enabled so the replicas split the scrape targets.
    controller = {
      type     = "deployment"
      replicas = 1
    }
  })
}

inputs = {
  chart_name       = local.chart_name
  chart_repository = local.chart_repository
  chart_version    = local.chart_version
  cluster_name     = dependency.cluster.outputs.cluster_name
  # Alloy talks only to the Kubernetes API and Grafana Cloud (which uses its own token), so it needs
  # no AWS role.
  create_pod_identity_association = false
  namespace                       = local.namespace
  release_name                    = local.helm_release_name
  values_as_yaml                  = local.values
}
