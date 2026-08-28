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

# Next 2 vars control EKS node scheduling
variable "eks_private_subnet_tags" {
  type = map(string)
}

variable "eks_public_subnet_tags" {
  type = map(string)
}

variable "name" {
  type = string
}

variable "single_nat_gateway" {
  type    = string
  default = true
}

variable "tags" {
  type = map(string)
}

variable "transit_gateway_name" {
  type    = string
  default = null
}

variable "vpc_gateway_endpoints" {
  type = list(string)
  default = ["s3"]
}

variable "vpc_interface_endpoints" {
  type = list(string)
  default = ["ecr.dkr", "ecr.api", "eks", "sts"]
}
