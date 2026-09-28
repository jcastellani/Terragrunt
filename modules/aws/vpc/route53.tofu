# This is a pure hack to create a private Route53 zone in
# this region and associate this VPC with it.  Can't create
# private zone without attached VPCs.
locals {
  create_private_zone = (var.name == var.primary_vpc_name) && length(var.associated_route53_zone_names) > 0
  # The primary VPC is already attached to the default zone inline (below), so skip it there only;
  # every other VPC still needs an association to it.
  associated_zones = toset([
    for z in var.associated_route53_zone_names : z
    if !(local.create_private_zone && z == var.default_route53_zone_name)
  ])
}

# This is a complete hack that creates a private R53 zone and associates the primary/main VPC
# with it when the that VPC is being created.  Gets around the chicken-egg issue with creating
# private R53 zones.  Private zones must be associated with a VPC at all times, but VPCs
# cannot be associated to a non-existent private zone.  So we automatically create a new
# private R53 zone and associate it with the default/main/primary VPC before we try to
# create any more VPC associations.
#
# This a a bit of a hack.  It requires that the default/main/primary VPC is created before
# the others.
resource "aws_route53_zone" "default" {
  count = local.create_private_zone ? 1 : 0
  name  = var.default_route53_zone_name
  tags  = var.tags
  vpc {
    vpc_id = module.vpc.vpc_id
  }

  # Other VPCs join this zone via aws_route53_zone_association. Without this, the inline vpc
  # block is treated as the exclusive list and every plan here would try to remove them.
  lifecycle {
    ignore_changes = [vpc]
  }
}

# Look up the existing private zones this VPC should join: the default zone for non-primary VPCs,
# plus any other zones in associated_route53_zone_names.
data "aws_route53_zone" "associated_zones" {
  for_each     = local.associated_zones
  name         = each.value
  private_zone = true
}

resource "aws_route53_zone_association" "this" {
  for_each = data.aws_route53_zone.associated_zones
  vpc_id   = module.vpc.vpc_id
  zone_id  = each.value.id
}
