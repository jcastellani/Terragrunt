variable "chart_version" {
  description = "Version of the external-dns Helm chart (not for EcternalDNS itself)"
  type        = string
  default     = "1.21.1"
}

variable "cluster_name" {
  type        = string
}

variable "create_pod_identity_agent_addon" {
  description = "Install the eks-pod-identity-agent addon. Leave false on EKS Auto Mode clusters (Pod Identity is built in)."
  type        = bool
  default     = false
}

variable "create_service_account" {
  type = bool
  default = true
}

variable "domain_filters" {
  description = "Hosted-zone DNS names ExternalDNS is allowed to manage. Empty = all zones in the account."
  type        = list(string)
  default     = []
}

variable "extra_helm_values" {
  description = "Additional Helm values merged (deep) overriding the chart defaults"
  type        = any
  default     = {}
}

variable "hosted_zone_arns" {
  description = "Route53 hosted-zone ARNs the IAM policy allows record changes on. Default: any zone."
  type        = list(string)
  default     = ["arn:aws:route53:::hostedzone/*"]
}

variable "namespace" {
  description = "Kubernetes namespace to install ExternalDNS into."
  type        = string
  default     = "external-dns"
}

variable "pod_identity_agent_addon_version" {
  description = "Version of the eks-pod-identity-agent addon. Null = the cluster's default version."
  type        = string
  default     = null
}

variable "service_account_name" {
  description = "Name of the Kubernetes ServiceAccount ExternalDNS runs as. Must match the Pod Identity association."
  type        = string
  default     = "external-dns"
}

variable "sources" {
  description = "Kubernetes resource types ExternalDNS watches for hostnames."
  type        = list(string)
  default     = ["service", "ingress"]
}

variable "sync_policy" {
  description = "ExternalDNS record management policy: \"upsert-only\" (never delete) or \"sync\" (delete orphans)."
  type        = string
  default     = "upsert-only"

  validation {
    condition     = contains(["upsert-only", "sync"], var.sync_policy)
    error_message = "sync_policy must be \"upsert-only\" or \"sync\"."
  }
}

variable "tags" {
  description = "Tags applied to the IAM resources."
  type        = map(string)
  default     = {}
}

variable "txt_owner_id" {
  description = "Unique owner ID stamped into TXT registry records so multiple clusters don't fight over the same zone. Typically the cluster name."
  type        = string
}

variable "txt_prefix" {
  description = "Prefix for the TXT registry records ExternalDNS creates alongside each managed record."
  type        = string
  default     = "extdns-"
}


variable "zone_type" {
  description = "Restrict ExternalDNS to \"public\" or \"private\" zones. Empty = both."
  type        = string
  default     = ""

  validation {
    condition     = contains(["", "public", "private"], var.zone_type)
    error_message = "zone_type must be \"\", \"public\", or \"private\"."
  }
}
