# No state filter: an AZ that's temporarily impaired must not drop out of the list and shift the
# others. The opt-in filter keeps Local/Wavelength Zones out.
data "aws_availability_zones" "azs" {
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  # The first az_count AZs (names come back sorted), so a new AZ added to the region lands at the
  # end and doesn't change which AZs -- or subnet CIDRs -- this VPC uses.
  azs = slice(data.aws_availability_zones.azs.names, 0, var.az_count)
  # VERY simple subnet layout here! One /24 per AZ: public at netnums 0..az_count-1, private at
  # private_subnet_netnum_offset onward. Both are fixed, so CIDRs never depend on the region.
  private_subnets = [
    for i, az in local.azs : cidrsubnet(var.cidr, 8, i + var.private_subnet_netnum_offset)
  ]
  public_subnets = [
    for i, az in local.azs : cidrsubnet(var.cidr, 8, i)
  ]
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.6"

  azs                     = local.azs
  cidr                    = var.cidr
  create_igw              = var.create_igw
  enable_dns_hostnames    = true
  enable_dns_support      = true
  enable_nat_gateway      = var.enable_nat_gateway
  enable_vpn_gateway      = var.enable_vpn_gateway
  map_public_ip_on_launch = true
  name                    = var.name
  private_subnets         = local.private_subnets
  private_subnet_tags     = var.eks_private_subnet_tags
  public_subnets          = local.public_subnets
  public_subnet_tags      = var.eks_public_subnet_tags
  single_nat_gateway      = var.single_nat_gateway
  tags                    = var.tags
}
