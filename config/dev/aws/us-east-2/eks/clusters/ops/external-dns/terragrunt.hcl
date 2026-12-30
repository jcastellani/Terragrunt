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

terraform {
  source = "${get_repo_root()}/modules/aws/helm"
}

locals {
  chart_repository = "https://kubernetes-sigs.github.io/external-dns/"
  chart_name       = "external-dns"
  chart_version    = "1.22.0"
  domainFilters = [
    include.root.locals.company_domain,
    "${local.env_cfg.locals.deployment_environment}.${include.root.locals.company_domain}"
  ]
  env_cfg           = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  helm_release_name = local.chart_name
  pod_identity_policies = [
    {
      effect    = "Allow"
      actions   = ["route53:ChangeResourceRecordSets"]
      resources = ["arn:aws:route53:::hostedzone/*"]
    },
    {
      effect = "Allow"
      actions = [
        "route53:ListHostedZones",
        "route53:ListResourceRecordSets",
        "route53:ListTagsForResource"
      ]
      resources = ["*"]
    }
  ]
  # Careful here.  The line below assume that our Helm release name uses "-" to separate
  # the name components.
  pod_identity_role_name = join("", [for word in split("-", local.helm_release_name) : title(word)])
  region_config          = read_terragrunt_config(find_in_parent_folders("region.hcl"))
  service_account_name   = local.helm_release_name
  values = yamlencode({
    domainFilters = [
      include.root.locals.company_domain,
      "${local.env_cfg.locals.deployment_environment}.${include.root.locals.company_domain}"
    ]
    policy   = "sync"
    provider = "aws"
    registry = "txt"
    serviceAccount = {
      create = true
      name   = local.helm_release_name
    }
    sources    = ["ingress", "service"]
    txtOwnerId = ""
    txtPrefix  = ""
    txtSuffix  = ""
  })
}

inputs = {
  chart_name             = local.chart_name
  chart_repository       = local.chart_repository
  chart_version          = local.chart_version
  cluster_name           = dependency.cluster.outputs.cluster_name
  namespace              = local.helm_release_name
  pod_identity_policies  = local.pod_identity_policies
  pod_identity_role_name = local.pod_identity_role_name
  release_name           = local.helm_release_name
  service_account_name   = local.service_account_name
  values_as_yaml         = local.values
}
