
variable "chart_name" {
  type = string
}

# Left unset (null) for a local chart path in `chart_name`, which the helm provider requires
# repository to be omitted for.
variable "chart_repository" {
  type    = string
  default = null
}

# Left unset (null) to use whatever version the chart itself declares, which is the local-chart
# norm since there's no repository index to resolve a version against.
variable "chart_version" {
  type    = string
  default = null
}

variable "cluster_name" {
  type = string
}

variable "namespace" {
  type = string
  default = "default"
}

# Whether to create a pod identity IAM role/association bound to this release's service account.
# Charts with no workload pod (e.g. one that only ships CRD resources) don't need one.
variable "create_pod_identity_association" {
  type    = bool
  default = true
}

variable "pod_identity_policies" {
  type = list(object({
    effect = string
    actions = list(string)
    resources = list(string)
  }))
  default = []
}

variable "pod_identity_role_name" {
  type    = string
  default = null
}

variable "release_name" {
  type = string
}

# Only used when create_pod_identity_association is true.
variable "service_account_name" {
  type    = string
  default = null
}

variable "tags" {
  type = map(string)
  default = {}
}

variable "values_as_yaml" {
  type = string
  default = ""
}
