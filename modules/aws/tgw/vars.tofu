variable "amazon_side_asn" {
  type    = number
  default = 65002
}

variable "description" {
  type = string
}

variable "name" {
  type = string
}

variable "tags" {
  type = map(string)
}

# Required for a Client VPN endpoint to attach directly to this TGW (transit_gateway_configuration)
# -- AWS reserves ENIs for it out of this range, not out of any attached VPC's CIDR. Must be /24+
# for IPv4, and must not overlap any attached VPC CIDR or Client VPN client_cidr_block.
variable "transit_gateway_cidr_blocks" {
  type    = list(string)
  default = []
}
