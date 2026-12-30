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

dependency "acm" {
  config_path = "../../../../acm"

  mock_outputs = {
    certificate_arns = {
      "atlantis.${include.root.locals.company_domain}" = "arn:aws:acm:us-east-2:000000000000:certificate/mock"
    }
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

# The IngressClass/IngressClassParams are plain Kubernetes objects, so this unit needs the
# kubernetes provider pointed at the cluster -- it isn't part of the root.hcl include chain.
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
  source = "${get_repo_root()}/modules/aws/eks/alb-ingress-class"
}

locals {
  cluster_config = read_terragrunt_config(find_in_parent_folders("cluster_config.hcl"))
  region_config  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
}

inputs = {
  name   = "alb"
  scheme = "internet-facing"
  certificate_arns = [
    dependency.acm.outputs.certificate_arns["atlantis.${include.root.locals.company_domain}"],
  ]
}
