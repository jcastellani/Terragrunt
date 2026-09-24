variable "name" {
  description = "Name of the IngressClass (and its IngressClassParams). Ingresses select it with ingressClassName."
  type        = string
  default     = "alb"
}

variable "scheme" {
  description = "ALB scheme: \"internet-facing\" (public subnets tagged kubernetes.io/role/elb) or \"internal\" (private subnets tagged kubernetes.io/role/internal-elb)."
  type        = string
  default     = "internet-facing"

  validation {
    condition     = contains(["internet-facing", "internal"], var.scheme)
    error_message = "scheme must be \"internet-facing\" or \"internal\"."
  }
}

variable "certificate_arns" {
  description = "ACM certificate ARNs for the ALB's HTTPS listener. Must be in the same region as the cluster."
  type        = list(string)
  default     = []
}
