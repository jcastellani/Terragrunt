variable "repositories" {
  type = map(object({
    encryption_type = optional(string, "AES256")
    read_write_arns = optional(list(string), [])
    scan_on_push    = optional(bool, true)
    mutable_tags    = optional(list(string), ["latest"])
  }))
}
