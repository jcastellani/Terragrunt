data "aws_region" "this" {}

resource "aws_vpc_endpoint" "interface" {
  for_each            = toset(var.vpc_interface_endpoints)
  private_dns_enabled = true # You'll regret changing this
  security_group_ids  = [aws_security_group.allow_internal_http.id]
  service_name        = "com.amazonaws.${data.aws_region.this.region}.${each.value}"
  subnet_ids          = module.vpc.private_subnets
  tags                = var.tags
  vpc_endpoint_type   = "Interface"
  vpc_id              = module.vpc.vpc_id
}

# Route tables come straight from the VPC module's outputs, not a tag lookup: a data source keyed
# only on vpc_id can read before the route tables exist on a VPC's first apply, leaving the
# endpoint off them until a second apply.
resource "aws_vpc_endpoint" "gateway" {
  for_each          = toset(var.vpc_gateway_endpoints)
  route_table_ids   = concat(module.vpc.private_route_table_ids, module.vpc.public_route_table_ids)
  tags              = var.tags
  service_name      = "com.amazonaws.${data.aws_region.this.region}.${each.value}"
  vpc_endpoint_type = "Gateway"
  vpc_id            = module.vpc.vpc_id
}
