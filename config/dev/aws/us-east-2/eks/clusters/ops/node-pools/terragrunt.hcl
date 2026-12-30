include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

include "env" {
  path = find_in_parent_folders("env.hcl")
}

dependency "cluster" {
  config_path = "../"
}

dependency "vpc" {
  config_path = "../../../../vpc/main"

  mock_outputs = {
    public_subnet_ids = ["subnet-mock"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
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
        args        = ["eks", "get-token", "--cluster-name", "${local.cluster_config.locals.cluster_name}", "--region", "${local.region_config.locals.aws_region}", "--output", "json"]
      }
    }
  EOF
}

terraform {
  source = "${get_repo_root()}/modules/aws/eks/node-pools"
}

locals {
  cluster_config = read_terragrunt_config(find_in_parent_folders("cluster_config.hcl"))
  region_config  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
}

inputs = {
  # Nodes only go in the public subnets: the private ones have no NAT gateway, so a node there can't
  # reach anything outside the VPC except through the VPC endpoints (e.g. Atlantis couldn't reach
  # GitHub). The built-in "default" NodeClass spans all six cluster subnets, so it can't be used.
  node_classes = [
    {
      name               = "public"
      role               = element(split("/", dependency.cluster.outputs.node_role_arn), 1)
      subnet_ids         = dependency.vpc.outputs.public_subnet_ids
      security_group_ids = [dependency.cluster.outputs.cluster_security_group_id]
    }
  ]

  # Graviton first, then amd64 for anything that can't run on arm64 (an image with no arm64 build,
  # or a pod pinned to kubernetes.io/arch=amd64). Both outrank the built-in pools (weight 0), which
  # use the "default" NodeClass and could still put a node in a private subnet.
  node_pools = [
    {
      name            = "graviton"
      architectures   = ["arm64"]
      weight          = 10
      node_class_name = "public"
    },
    {
      name            = "amd64"
      architectures   = ["amd64"]
      weight          = 5
      node_class_name = "public"
    },
  ]
}
