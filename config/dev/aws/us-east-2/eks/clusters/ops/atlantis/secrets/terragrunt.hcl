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

# The namespace and Secrets use the hashicorp/kubernetes provider directly, against the ops cluster.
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
  # Values from parent units
  env_config     = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  region_config  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
  cluster_config = read_terragrunt_config(find_in_parent_folders("cluster_config.hcl"))


  ssm_prefix = "/ops/${local.env_config.locals.deployment_environment}/atlantis"
}

# The Secrets the Atlantis chart reads, copied from SSM on apply (the values end up in this unit's
# state). After changing a parameter in SSM, re-apply this unit and restart the Atlantis pod.
inputs = {
  # Created here rather than by the Helm release, so the Secrets exist before the Atlantis pod
  # starts (the parent unit depends on this one).
  namespaces = ["atlantis"]

  secrets = {
    # GitHub App credentials; must match vcsSecretName in the parent unit's chart values. The chart
    # mounts key.pem as /var/github-app/key.pem.
    "atlantis-vcs" = {
      namespace = "atlantis"
      data = {
        "key.pem"     = "${local.ssm_prefix}/github-app-key"
        github_secret = "${local.ssm_prefix}/github-webhook-secret"
      }
    }
    # Web UI login; must match basicAuthSecretName in the parent unit's chart values. /events
    # (GitHub webhooks) and /healthz stay open; Atlantis exempts them from basic auth.
    "atlantis-basic-auth" = {
      namespace = "atlantis"
      data = {
        username = "${local.ssm_prefix}/basic-auth-username"
        password = "${local.ssm_prefix}/basic-auth-password"
      }
    }
  }
}
