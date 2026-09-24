locals {
  public_zones  = { for pz in var.public_zones : pz.name => pz }
  private_zones = { for pz in var.private_zones : pz.name => pz }

  public_records = merge([
    for pz in var.public_zones : {
      for r in pz.records : "${pz.name}-${r.name}-${r.type}" => merge(r, { zone_name = pz.name })
    }
  ]...)
}

resource "aws_route53_zone" "public" {
  for_each = local.public_zones
  name = each.key
  tags = each.value.tags
  force_destroy = false
}

resource "aws_route53_record" "public_records" {
  for_each = local.public_records
  zone_id = aws_route53_zone.public[each.value.zone_name].zone_id
  name    = each.value.name
  ttl     = each.value.ttl
  type    = each.value.type
  records = each.value.values
}

resource "aws_route53_zone" "private" {
  for_each = local.private_zones
  name = each.key
  tags = each.value.tags
  force_destroy = false

  # Private zones require at least one VPC at creation (var validation in vars.tofu enforces
  # associated_vpcs is non-empty whenever create_private_zone = true).
  dynamic "vpc" {
    for_each = each.value.associated_vpcs
    content {
      vpc_id = each.value.associated_vpcs.vpc.value
    }
  }

  lifecycle {
    # Any VPCs attached later via a separate aws_route53_zone_association resource update the
    # zone's VPC list in AWS; without this, this resource's next plan tries to "fix" that back to
    # just what's declared above.
    ignore_changes = [vpc]
  }
}
