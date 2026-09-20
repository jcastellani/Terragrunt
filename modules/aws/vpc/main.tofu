data "aws_availability_zones" "available_azs" {
  state = "available"
}

locals {
  azs = data.aws_availability_zones.available_azs.names
  # VERY simple subnet layout here!
  private_subnets = [
    for i, az in local.azs : cidrsubnet(var.cidr, 8, i + length(local.azs))
  ]
  public_subnets = [
    for i, az in local.azs : cidrsubnet(var.cidr, 8, i)
  ]
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = ">= 6.6"

  azs                     = local.azs
  cidr                    = var.cidr
  create_igw              = var.create_igw
  enable_dns_hostnames    = true
  enable_dns_support      = true
  enable_nat_gateway      = false
  enable_vpn_gateway      = false
  map_public_ip_on_launch = true
  name                    = var.name
  private_subnets         = local.private_subnets
  private_subnet_tags     = var.eks_private_subnet_tags
  public_subnets          = local.public_subnets
  public_subnet_tags      = var.eks_public_subnet_tags
  single_nat_gateway      = var.single_nat_gateway
  tags                    = var.tags
}
