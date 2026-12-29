include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

include "env" {
  path = find_in_parent_folders("env.hcl")
}

terraform {
  source = "${get_repo_root()}/modules/aws/acm/"
}

dependency "route53" {
  config_path = "${get_repo_root()}/config/global/aws/route53"

  mock_outputs = {
    public_zone_ids = {
      (include.root.locals.company_domain) = "Z00000000MOCKZONEID"
    }
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

locals {
  certificates = [
    {
      domain_name = "${include.root.locals.company_domain}"
      subject_alternate_names = [
        "*.${include.root.locals.company_domain}"
      ]
      zone_name = "${include.root.locals.company_domain}"
    },
    {
      domain_name             = "atlantis.${include.root.locals.company_domain}"
      subject_alternate_names = []
      zone_name               = "${include.root.locals.company_domain}"
    },
    {
      domain_name             = "vpn.${include.root.locals.company_domain}"
      subject_alternate_names = []
      zone_name               = "${include.root.locals.company_domain}"
    }
  ]
}

inputs = {
  certificates = local.certificates
}