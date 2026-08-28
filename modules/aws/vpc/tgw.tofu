# --- TGW attachment for this VPC ---
data aws_caller_identity current {}

data "aws_ec2_transit_gateway" "this" {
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
  dns_support                                     = "enable"
  subnet_ids                                      = module.vpc.private_subnets
  tags                                            = var.tags
  transit_gateway_default_route_table_association = true
  transit_gateway_default_route_table_propagation = true
  transit_gateway_id                              = data.aws_ec2_transit_gateway.this.id
  vpc_id                                          = module.vpc.vpc_id
  lifecycle {
    enabled = var.transit_gateway_name != null
  }
}
