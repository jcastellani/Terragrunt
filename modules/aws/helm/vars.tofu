
variable "chart_name" {
  type = string
}

variable "chart_repository" {
  type = string
}

variable "chart_version" {
  type = string
}

variable "cluster_name" {
  type = string
}

variable "namespace" {
  type = string
  default = "default"
}

variable "pod_identity_policies" {
  type = list(object({
    effect = string
    actions = list(string)
    resources = list(string)
  }))
}

variable "pod_identity_role_name" {
  type = string
}

variable "release_name" {
  type = string
}

variable "service_account_name" {
  type = string
}

variable "tags" {
  type = map(string)
  default = {}
}

variable "values_as_yaml" {
  type = string
  default = ""
}
