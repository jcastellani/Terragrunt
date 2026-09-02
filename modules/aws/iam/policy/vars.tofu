variable "policies" {
  type = map(object({  # Mapping of policy name -> policy object
    description = optional(string)
    path = optional(string)
    policy = string
    tags = optional(map(string))
  }))
}

variable "tags" {
  type = map(string)
  default = {}
}
