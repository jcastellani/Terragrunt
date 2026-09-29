locals {
  create_private_zone = var.is_primary_vpc_for_env && length(var.associated_route53_zone_names) > 0
  # The primary VPC is already attached to the default zone inline (below), so skip it there only;
  # every other VPC still needs an association to it.
  associated_zones = toset([
    for z in var.associated_route53_zone_names : z
    if !(local.create_private_zone && z == var.default_route53_zone_name)
  ])
}

# This is a hack that creates a private R53 zone and associates the primary VPC (see is_primary_vpc_for_env) with it
# when that VPC is being created.  Gets around the chicken-egg issue with creating private R53 zones.  Private zones
# must be associated with a VPC at all times (including create time), and VPCs cannot be associated to a non-existent
# private zone.  So we automatically create a new private R53 zone and associate it with the primary VPC before we try
# to create any other VPC associations.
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

# --- Route 53 Resolver inbound endpoint ---
# The Amazon-provided resolver (VPC CIDR + 2) only answers queries that originate inside this VPC,
# so anything reaching the VPC through the TGW -- e.g. a TGW-attached Client VPN endpoint, whose
# client source IPs aren't NATed -- can't use it. An inbound endpoint puts resolver ENIs in this
# VPC's private subnets that do answer those queries, including for its private Route 53 zones.
# It's billed per ENI-hour.
locals {
  inbound_resolver_enabled = length(var.inbound_resolver_allowed_cidrs) > 0
}

resource "aws_security_group" "inbound_resolver" {
  count = local.inbound_resolver_enabled ? 1 : 0

  vpc_id = module.vpc.vpc_id
  name   = "${var.name}-inbound-resolver"
  egress {
    cidr_blocks = ["0.0.0.0/0"]
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
  }
  ingress {
    cidr_blocks = var.inbound_resolver_allowed_cidrs
    protocol    = "udp"
    from_port   = 53
    to_port     = 53
  }
  ingress {
    cidr_blocks = var.inbound_resolver_allowed_cidrs
    protocol    = "tcp"
    from_port   = 53
    to_port     = 53
  }
  tags = var.tags
}

# AWS requires at least two IPs, in different AZs; the first two private subnets give us that.
resource "aws_route53_resolver_endpoint" "inbound" {
  count = local.inbound_resolver_enabled ? 1 : 0

  name               = "${var.name}-inbound"
  direction          = "INBOUND"
  security_group_ids = [aws_security_group.inbound_resolver[0].id]

  dynamic "ip_address" {
    for_each = slice(module.vpc.private_subnets, 0, 2)
    content {
      subnet_id = ip_address.value
    }
  }

  tags = var.tags
}
