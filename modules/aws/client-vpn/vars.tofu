variable "authorized_target_cidrs" {
  description = "Destination CIDRs clients are authorized to reach and routed to via each associated subnet. Each associated subnet's own VPC CIDR is already reachable automatically (AWS adds that route for you) -- list ranges beyond that, e.g. \"10.0.0.0/8\" for everything behind a Transit Gateway."
  type        = list(string)
  default     = ["10.0.0.0/8"]
}

variable "ca_validity_hours" {
  description = "Validity period of the generated CA certificate."
  type        = number
  default     = 87600 # 10 years
}

variable "certificate_organization" {
  description = "Organization field stamped into the generated CA/server/client certificates."
  type        = string
  default     = "Fire Goat Technologies"
}

variable "client_cidr_block" {
  description = "CIDR pool clients are assigned addresses from. Must be a /12-/22, and must not overlap the VPC's CIDR or any authorized_target_cidrs."
  type        = string
  default     = "172.16.0.0/22"
}

variable "client_common_names" {
  description = "Common Name for each client certificate to generate, one per person/device. Not uploaded anywhere -- distribute the generated cert/key (see the client_configs output) out of band to build each .ovpn profile."
  type        = list(string)
  default     = ["client1"]
}

variable "client_validity_hours" {
  description = "Validity period of each generated client certificate."
  type        = number
  default     = 8760 # 1 year
}

variable "dns_servers" {
  description = "DNS servers pushed to clients. There's no single home VPC to auto-derive this from in TGW mode -- set it explicitly, e.g. the Amazon-provided resolver (VPC CIDR + 2) of whichever spoke VPC holds your private Route 53 zone. Null = client's local DNS is used, and private/internal names won't resolve."
  type        = list(string)
  default     = null
}

variable "endpoint_public_dns_name" {
  type = string
}

variable "endpoint_public_dns_zone" {
  type = string
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention for Client VPN connection logs."
  type        = number
  default     = 90
}

variable "name" {
  description = "Name for the Client VPN endpoint and related resources (CA/server cert CN, tags, log group)."
  type        = string
}

variable "server_certificate_arn" {
  description = "ACM ARN of the server's TLS certificate (e.g. for endpoint_dns_name)."
  type        = string
}

variable "server_validity_hours" {
  description = "Validity period of the generated server certificate."
  type        = number
  default     = 87600 # 10 years
}

variable "split_tunnel" {
  description = "true = only route traffic for authorized_target_cidrs over the VPN (default; needs no extra internet egress setup). false = route ALL client traffic through the VPN, which requires the associated subnets to have their own internet egress (NAT/IGW)."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags applied to the endpoint and the log group."
  type        = map(string)
  default     = {}
}

variable "transit_gateway_id" {
  description = "Transit Gateway to attach the Client VPN endpoint to directly, instead of a VPC. Every spoke VPC attached to this TGW becomes reachable through its own route table -- see authorized_target_cidrs."
  type        = string
}

variable "transit_gateway_availability_zones" {
  description = "AZs to place the endpoint's (implicit) TGW attachment network interfaces in. Use 2+ for HA."
  type        = list(string)
}


variable "transport_protocol" {
  description = "udp or tcp."
  type        = string
  default     = "udp"

  validation {
    condition     = contains(["udp", "tcp"], var.transport_protocol)
    error_message = "transport_protocol must be \"udp\" or \"tcp\"."
  }
}

