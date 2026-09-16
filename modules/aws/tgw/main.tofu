module "tgw" {
  source  = "terraform-aws-modules/transit-gateway/aws"
  version = "~> 3.3"

  name                                   = var.name
  description                            = var.description
  amazon_side_asn                        = var.amazon_side_asn
  enable_default_route_table_association = true
  enable_default_route_table_propagation = true
  enable_dns_support                     = true
  share_tgw                              = false
  tags                                   = var.tags
  transit_gateway_cidr_blocks            = var.transit_gateway_cidr_blocks
}
