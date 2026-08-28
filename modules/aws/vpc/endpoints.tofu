resource "aws_vpc_endpoint" "interface" {
  for_each = toset(var.vpc_interface_endpoints)
  private_dns_enabled = true # You'll regret changing this
  security_group_ids = [aws_security_group.allow_internal_http.id]
  service_name      = "com.amazonaws.${var.aws_region_name}.${each.value}"
  subnet_ids        = module.vpc.private_subnets
  tags              = var.tags
  vpc_endpoint_type = "Interface"
  vpc_id            = module.vpc.vpc_id
}

data "aws_route_tables" "vpc_route_tables" {
  tags   = var.tags
  vpc_id = module.vpc.vpc_id
}

resource "aws_vpc_endpoint" "gateway" {
  for_each = toset(var.vpc_gateway_endpoints)
  route_table_ids   = data.aws_route_tables.vpc_route_tables.ids
  tags              = var.tags
  service_name      = "com.amazonaws.${var.aws_region_name}.${each.value}"
  vpc_endpoint_type = "Gateway"
  vpc_id            = module.vpc.vpc_id
}
