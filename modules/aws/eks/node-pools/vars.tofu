variable "node_pools" {
  description = "Custom Auto Mode NodePools. Unset fields default to the built-in general-purpose pool's settings."
  type = list(object({
    name = string
    # Higher weight is tried first. The built-in pools have none, so anything > 0 beats them.
    weight              = optional(number, 10)
    architectures       = optional(list(string), ["arm64"])
    capacity_types      = optional(list(string), ["on-demand"])
    instance_categories = optional(list(string), ["c", "m", "r"])
    # Instances must be newer than this generation (e.g. 4 allows c5/m7g/r6g, but not c4).
    min_instance_generation = optional(number, 4)
    node_class_name         = optional(string, "default")
  }))
  default = []

  validation {
    condition = alltrue([
      for p in var.node_pools : alltrue([for a in p.architectures : contains(["amd64", "arm64"], a)])
    ])
    error_message = "architectures may only contain \"amd64\" and \"arm64\"."
  }
}

variable "node_classes" {
  description = "Custom Auto Mode NodeClasses, for pools that need different subnets, security groups or node role than the built-in \"default\" class. Pools select one with node_class_name."
  type = list(object({
    name = string
    # IAM role *name* (not ARN) the nodes run as. It needs an EKS access entry of type EC2, which
    # Auto Mode's node role already has.
    role               = string
    subnet_ids         = list(string)
    security_group_ids = list(string)
    ephemeral_storage_size = optional(string, "80Gi")
  }))
  default = []
}
