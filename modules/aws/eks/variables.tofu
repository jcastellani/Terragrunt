variable "admin_principal_arns" {
  description = "IAM principal ARNs (users/roles) to grant EKS cluster-admin access via access entries."
  type        = list(string)
  default     = []
}

variable "aws_region" {
  description = "AWS region (passed through from root inputs)."
  type        = string
}

variable "cluster_name" {
  description = "Name of the EKS cluster."
  type        = string
}

variable "endpoint_public_access" {
  description = "Whether the cluster API endpoint is publicly reachable."
  type        = bool
  default     = true
}

variable "kubernetes_version" {
  description = "Kubernetes version for the control plane."
  type        = string
  default     = "1.36"
}

variable "node_pools" {
  description = "AWS-managed Auto Mode node pool presets to enable. Common values: \"general-purpose\", \"system\"."
  type        = list(string)
  default     = ["general-purpose", "system"]
}

variable "public_access_cidrs" {
  description = "CIDR blocks allowed to reach the public API endpoint (only relevant if endpoint_public_access = true)."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "subnet_ids" {
  description = "Subnet IDs (private + public) for the cluster's VPC config. Auto Mode launches nodes into these subnets."
  type        = list(string)
}

variable "tags" {
  description = "Tags applied to the cluster and its IAM roles."
  type        = map(string)
  default     = {}
}
