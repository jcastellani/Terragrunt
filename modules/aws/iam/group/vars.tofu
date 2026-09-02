variable "groups" {
  description = "Map IAM group name to group object"
  type = map(object({
    managed_policy_names = optional(set(string), [])
    path                 = optional(string, "/")
  }))
}
