variable "amazon_side_asn" {
  description = "Private BGP ASN (64512-65534 or 4200000000-4294967294) for the AWS side of the transit gateway."
  type        = number
}

variable "description" {
  type        = string
}

variable "name" {
  type        = string
}

variable "tags" {
  type        = map(string)
}

# Required for a Client VPN endpoint to attach directly to this TGW. AWS reserves 2 IPs per AZ in
# the region, per endpoint, from this range. Must be /24 or larger for IPv4, and must not overlap
# the Client VPN client_cidr_block, any attached VPC CIDR, or any other network reachable via the TGW.
variable "transit_gateway_cidr_blocks" {
  description = "CIDR blocks for the transit gateway. Required when a Client VPN endpoint attaches directly to it."
  type        = list(string)
  default     = []
}
