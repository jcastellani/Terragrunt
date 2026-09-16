variable "certificates" {
  type = list(object({
    domain_name = string
    subject_alternate_names = list(string)
    zone_name = string
  }))
}
