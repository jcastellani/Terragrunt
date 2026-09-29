include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

terraform {
  source = "${get_repo_root()}/modules/aws/client-vpn"
}

dependency "acm" {
  config_path = "../acm/"

  mock_outputs = {
    certificate_arns = {
      tgw_output                       = "mock-tgw-output"
      (local.endpoint_public_dns_name) = "arn:aws:acm:us-east-2:000000000000:certificate/mock"
    }
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

dependency "tgw" {
  config_path                             = "../tgw"
  mock_outputs                            = { id = "tgw-mock" }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

dependency "vpc" {
  config_path                             = "../vpc/main"
  mock_outputs                            = { inbound_resolver_ips = ["10.0.3.10", "10.0.4.10"] }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

locals {
  aws_cfg                  = read_terragrunt_config(find_in_parent_folders("aws_config.hcl"))
  client_cidr_block        = "172.16.0.0/22"
  endpoint_public_dns_name = "vpn.${include.root.locals.company_domain}"
  endpoint_public_dns_zone = include.root.locals.company_domain
  env_cfg                  = read_terragrunt_config(find_in_parent_folders("env_config.hcl"))
  log_retention_days       = 7
  region_config             = read_terragrunt_config(find_in_parent_folders("region_config.hcl"))
  tags = merge(
    include.root.locals.tags,
    local.env_cfg.locals.tags,
    local.aws_cfg.locals.tags,
    local.region_config.locals.tags,
    { ClientVPN = "True" }
  )
}

inputs = {
  client_common_names = [
    "jonathan"  #FIXME!
  ]

  # Stamped into the CA and client certs -- changing it regenerates both, invalidating every
  # client's .ovpn profile.
  certificate_organization = include.root.locals.company_name
  client_cidr_block        = local.client_cidr_block
  # Route 53 Resolver inbound endpoint in the main VPC, which owns the private zone. No VPC's VPC+2 resolver is
  # reachable from a TGW-attached endpoint.
  dns_servers                        = dependency.vpc.outputs.inbound_resolver_ips
  endpoint_public_dns_name           = local.endpoint_public_dns_name
  endpoint_public_dns_zone           = local.endpoint_public_dns_zone
  log_retention_days                 = local.log_retention_days
  name                               = "${local.env_cfg.locals.deployment_environment}-vpn"
  server_certificate_arn              = dependency.acm.outputs.certificate_arns[local.endpoint_public_dns_name]
  tags                               = local.tags
  transit_gateway_id                 = dependency.tgw.outputs.id
  transit_gateway_availability_zones = ["us-east-2a", "us-east-2b", "us-east-2c"]
}
