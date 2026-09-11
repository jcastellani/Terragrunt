# --- TGW attachment for this VPC ---
# Everything here is gated on var.transit_gateway_name being set, so a VPC that
# isn't meant to join the TGW just skips the lookup, the attachment, and the routes.

data "aws_caller_identity" "current" {}

locals {
  tgw_enabled = var.transit_gateway_name != null

  # Static keys so for_each is known at plan time even though the route table
  # IDs themselves aren't created yet.
  tgw_route_tables = local.tgw_enabled ? merge(
    { for i, id in module.vpc.private_route_table_ids : "private-${i}" => id },
    { for i, id in module.vpc.public_route_table_ids : "public-${i}" => id },
  ) : {}

  tgw_routes = {
    for pair in setproduct(keys(local.tgw_route_tables), var.transit_gateway_routed_cidrs) :
    "${pair[0]}|${pair[1]}" => {
      route_table_id = local.tgw_route_tables[pair[0]]
      cidr           = pair[1]
    }
  }
}

data "aws_ec2_transit_gateway" "this" {
  count = local.tgw_enabled ? 1 : 0

  filter {
    name   = "tag:Name"
    values = [var.transit_gateway_name]
  }
  filter {
    name   = "owner-id"
    values = [data.aws_caller_identity.current.account_id]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}

resource "aws_ec2_transit_gateway_vpc_attachment" "this" {
  count = local.tgw_enabled ? 1 : 0

  dns_support                                     = "enable"
  subnet_ids                                      = module.vpc.private_subnets
  tags                                            = var.tags
  transit_gateway_default_route_table_association = true
  transit_gateway_default_route_table_propagation = true
  transit_gateway_id                              = data.aws_ec2_transit_gateway.this[0].id
  vpc_id                                          = module.vpc.vpc_id
}

# Route the TGW-reachable CIDR ranges out of this VPC's subnet route tables and
# into the TGW. The VPC's own CIDR stays a local route (more specific), so a
# broad summary like 10.0.0.0/8 is safe here.
resource "aws_route" "tgw" {
  for_each = local.tgw_routes

  route_table_id         = each.value.route_table_id
  destination_cidr_block = each.value.cidr
  transit_gateway_id     = data.aws_ec2_transit_gateway.this[0].id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.this]
}
