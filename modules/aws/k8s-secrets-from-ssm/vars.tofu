variable "namespaces" {
  description = "Namespaces to create. Only list ones nothing else owns: destroying this module deletes them."
  type        = list(string)
  default     = []
}

variable "secrets" {
  description = "Secrets to create, keyed by Secret name. data maps each Secret key to the SSM parameter name its value comes from."
  type = map(object({
    namespace = optional(string, "default")
    type      = optional(string, "Opaque")
    labels    = optional(map(string), {})
    data      = map(string)
  }))
  default = {}
}
