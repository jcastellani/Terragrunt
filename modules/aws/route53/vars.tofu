variable "public_zones" {
  type = list(object({
    name = string
    tags = optional(map(string), {})
    records = list(object({
      name   = string
      ttl    = optional(number, 300)
      type   = string
      alias_type = optional(string, null)
      alias_name = optional(string, null)
      values = list(string)
    }))
  }))
}

variable "private_zones" {
  type = list(object({
    name = string
    tags = optional(map(string), {})
    associated_vpcs = list(string)
    records = list(object({
      name = string
      ttl = optional(number, 300)
      type = string
      values = list(string)
    }))
  }))
}

