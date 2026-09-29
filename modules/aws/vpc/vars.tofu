variable "associated_route53_zone_names" {
  description = "Private Route 53 zones to associate this VPC with. On the primary VPC, a non-empty list also creates default_route53_zone_name; other VPCs associate with that existing zone."
  type        = set(string)
  default     = []
}

variable "az_count" {
  description = "Number of AZs to spread subnets across (the first az_count in the region, by name). Changing it adds/removes subnets and everything in them, so pick it once per VPC."
  type        = number
  default     = 3

  validation {
    condition     = var.az_count >= 2
    error_message = "az_count must be at least 2 (the resolver endpoint and TGW attachment need 2 AZs)."
  }
}

variable "cidr" {
  description = "IPv4 CIDR block of the VPC. Each subnet is this prefix + 8 bits (a /16 gives /24s). Must not overlap any other TGW-attached VPC, the TGW CIDR, or the Client VPN client pool."
  type        = string
}

variable "create_igw" {
  description = "Whether to create an internet gateway for the public subnets."
  type        = bool
  default     = false
}

variable "default_route53_zone_name" {
  description = "Name of the private Route 53 zone the primary VPC creates and every other VPC associates with."
  type        = string
}

variable "eks_private_subnet_tags" {
  description = "Tags for the private subnets, e.g. kubernetes.io/role/internal-elb so EKS can place internal load balancers there."
  type        = map(string)
}

variable "eks_public_subnet_tags" {
  description = "Tags for the public subnets, e.g. kubernetes.io/role/elb so EKS can place internet-facing load balancers there."
  type        = map(string)
}

variable "enable_nat_gateway" {
  description = "Whether to create NAT gateway(s) so private subnets get internet egress. Needs create_igw."
  type        = bool
  default     = false
}

variable "enable_vpn_gateway" {
  description = "Whether to create a virtual private gateway (for Site-to-Site VPN or Direct Connect) attached to this VPC."
  type        = bool
  default     = false
}

variable "inbound_resolver_allowed_cidrs" {
  description = "Source CIDRs allowed to query this VPC's Route 53 Resolver inbound endpoint, e.g. a TGW-attached Client VPN's client_cidr_block. Empty = don't create the endpoint (it's billed per IP per hour)."
  type        = list(string)
  default     = []
}

variable "internal_cidrs" {
  description = "Source CIDRs this VPC's security groups treat as internal (HTTP/S, 8080, SSH, ICMP, and the interface endpoints). Typically every TGW-reachable VPC range plus the Client VPN client pool."
  type        = list(string)
}

variable "is_primary_vpc_for_env" {
  description = "Whether this is the environment's primary VPC, which creates the default private Route 53 zone (default_route53_zone_name) that every other VPC associates with. Exactly one VPC per environment should set it, and it must be applied before the others."
  type        = bool
  default     = false
}

variable "name" {
  description = "Name of the VPC, used for its Name tag and as a prefix for related resources."
  type        = string
}

variable "private_subnet_netnum_offset" {
  description = "Subnet netnum where private subnets start (public subnets start at 0). Must be >= az_count so the ranges don't overlap. Changing it replaces every private subnet. Very likely NOT what we want."
  type        = number
  default     = 3

  validation {
    condition     = var.private_subnet_netnum_offset >= var.az_count
    error_message = "private_subnet_netnum_offset must be >= az_count, or private subnets overlap public ones."
  }
}

variable "single_nat_gateway" {
  description = "When enable_nat_gateway is true: one NAT gateway shared by all AZs (cheaper) instead of one per private subnet."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags applied to all resources this module creates."
  type        = map(string)
}

variable "tgw_id" {
  description = "ID of the Transit Gateway to attach this VPC to (pass the tgw unit's id output). Null = don't attach, and skip the TGW routes."
  type        = string
  default     = null
}

variable "transit_gateway_routed_cidrs" {
  description = "Destination CIDRs routed from every route table in this VPC to the TGW. Only used when tgw_id is set. The VPC's own CIDR stays a local route, so a summary like 10.0.0.0/8 is safe."
  type        = list(string)
  default     = ["10.0.0.0/8"]
}

variable "vpc_gateway_endpoints" {
  description = "AWS services to create gateway VPC endpoints for (e.g. s3), attached to every route table."
  type        = list(string)
  default     = ["s3"]
}

variable "vpc_interface_endpoints" {
  description = "AWS services to create interface VPC endpoints for, with private DNS, in the private subnets."
  type        = list(string)
  default     = ["ecr.dkr", "ecr.api", "eks", "sts"]
}
