locals {
  certificates = { for c in var.certificates : c.domain_name => c }
  zone_names   = distinct([for c in var.certificates : c.zone_name])
}

data "aws_route53_zone" "zones" {
  for_each     = toset(local.zone_names)
  name         = each.value
  private_zone = false
}

module "acm" {
  source  = "terraform-aws-modules/acm/aws"
  version = "~> 4.0"
  for_each = local.certificates

  domain_name = each.key
  zone_id     = data.aws_route53_zone.zones[each.value.zone_name].id
  validation_method = "DNS"

  subject_alternative_names = each.value.subject_alternate_names
  wait_for_validation = true

  tags = {
    Name = each.value.domain_name
  }
}
