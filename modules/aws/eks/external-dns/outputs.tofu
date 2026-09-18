output "external_dns_iam_role_arn" {
  value       = aws_iam_role.external_dns.arn
  description = "The ARN of the IAM role for ExternalDNS Pod Identity"
}

output "iam_role_arn" {
  description = "ARN of the IAM role ExternalDNS assumes via EKS Pod Identity."
  value       = aws_iam_role.external_dns.arn
}

output "namespace" {
  description = "Namespace ExternalDNS is installed in."
  value       = var.namespace
}

output "service_account_name" {
  description = "ServiceAccount ExternalDNS runs as."
  value       = var.service_account_name
}

output "helm_release_name" {
  description = "Name of the Helm release."
  value       = helm_release.external_dns.name
}
