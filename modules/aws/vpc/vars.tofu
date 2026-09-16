variable "associated_route53_zone_names" {
  type = set(string)
  default = []
}

variable "aws_region_name" {
  type = string
}

variable "cidr" {
  type = string
}

variable "create_igw" {
  type    = bool
  default = false
}

variable "default_route53_zone_name" {
  type = string
}

# Next 2 vars control EKS node scheduling
variable "eks_private_subnet_tags" {
  type = map(string)
}

variable "eks_public_subnet_tags" {
  type = map(string)
}

variable "enable_nat_gateway" {
  type = bool
  default = false
}

variable "enable_vpn_gateway" {
  type = bool
  default = false
}

variable "name" {
  type = string
}

variable "primary_vpc_name" {
  type = string
  default = "main"
}

variable "single_nat_gateway" {
  type    = string
  default = true
}

variable "tags" {
  type = map(string)
}

# Name tag of the TGW this VPC attaches to. Null = don't attach (skip the lookup,
# the attachment, and the routes).
variable "transit_gateway_name" {
  type    = string
  default = null
}

# Destination CIDRs routed from this VPC's route tables to the TGW. Only used when
# transit_gateway_name is set. The VPC's own CIDR remains a local route.
variable "transit_gateway_routed_cidrs" {
  type    = list(string)
  default = ["10.0.0.0/8"]
}

variable "vpc_gateway_endpoints" {
  type = list(string)
  default = ["s3"]
}

variable "vpc_interface_endpoints" {
  type = list(string)
  default = ["ecr.dkr", "ecr.api", "eks", "sts"]
}
