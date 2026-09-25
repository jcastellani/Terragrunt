include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

dependency "cluster" {
  config_path = "../"
}

# NodePools are plain Kubernetes objects, so this unit needs the kubernetes provider pointed at
# the cluster -- it isn't part of the root.hcl include chain.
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
  source = "${get_repo_root()}/modules/aws/eks/node-pools"
}

locals {
  cluster_config = read_terragrunt_config(find_in_parent_folders("cluster_config.hcl"))
  region_config  = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
}

inputs = {
  # Graviton first. The built-in general-purpose pool (amd64) stays enabled in the cluster unit as
  # the fallback for anything that can't run on arm64, e.g. an image with no arm64 build or a pod
  # pinned to kubernetes.io/arch=amd64.
  node_pools = [
    {
      name          = "graviton"
      architectures = ["arm64"]
    }
  ]
}
