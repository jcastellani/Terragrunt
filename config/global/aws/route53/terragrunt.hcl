include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

terraform {
  source = "${get_repo_root()}/modules/aws/route53"
}

locals {
  domain_registrar = {
    name = "porkbun.com"
    mail_servers = [
      "10 fwd1.porkbun.com",
      "20 fwd2.porkbun.com"
    ]
  }
  # The company website, hosted on Wix and connected by "pointing" (the domain's DNS stays here).
  # The values below are the ones Wix gives for that connection.
  wix_site = {
    apex_addresses = ["185.230.63.107"]
    www_cname_target     = "pointing.wixdns.net"
  }
  private_zones = []
  public_zones = [
    {
      name = include.root.locals.company_domain
      records = [
        {
          name   = include.root.locals.company_domain
          ttl    = 3600
          type   = "A"
          values = local.wix_site.apex_addresses
        },
        {
          name   = "www.${include.root.locals.company_domain}"
          ttl    = 3600
          type   = "CNAME"
          values = [local.wix_site.www_cname_target]
        },
        {
          name   = include.root.locals.company_domain
          ttl    = 300
          type   = "MX"
          values = local.domain_registrar.mail_servers
        },
        {
          name   = include.root.locals.company_domain
          ttl    = 300
          type   = "TXT"
          values = ["v=spf1 include:_spf.porkbun.com ~all"]
        },
        {
          name = "_acme-challenge.${include.root.locals.company_domain}",
          ttl  = 300
          type = "TXT"
          values = [
            "aAVazbUKohoXrl_vIZWWT4ghZy7dr7O1ZeulDFzWsRI",
            "ZrfYoqrQfWHXvCXzjBLB40B0gM9bPXuDictxJ5DUZLg"
          ]
        },
        {
          name = "_dmarc.default._domainkey.firegoattech.com"
          ttl  = 300
          type = "TXT"
          values = [
            "v=DKIM1; k=rsa; p=MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCjlClDT2TQM9PGrhYwq9QYP829Gv2BKkuxnI8+Lv6z4pcSXlZLAAkS55FcT/ybfBSMuNXvFzz3tGslRJHEGn4dpPOpCsKYYxXRRFTgc/3Xd5j/3gAfd69ViCGpHRRcTtg7bm0SW/a2ztriqHDxitbdaKouN7oI38pvQZVuWjwb2wIDAQAB"
          ]
        },
      ]
    }
  ]

  local_tags = {
    Route53 = "True"
  }
  tags = merge(
    include.root.locals.tags,
    local.local_tags
  )
}

inputs = {
  public_zones  = local.public_zones
  private_zones = local.private_zones
}

# Not in an environment, so no env.hcl: generate the aws provider here, with company-wide tags.
generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "${include.root.locals.aws_region}"
  default_tags {
    tags = ${jsonencode(include.root.locals.tags)}
  }
}
EOF
}
