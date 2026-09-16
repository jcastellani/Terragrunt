output "certificate_arns" {
  description = "ARN of each ACM certificate, keyed by domain_name."
  value       = { for k, m in module.acm : k => m.acm_certificate_arn }
}

output "certificate_statuses" {
  description = "Status of each certificate (e.g. PENDING_VALIDATION or ISSUED), keyed by domain_name."
  value       = { for k, m in module.acm : k => m.acm_certificate_status }
}

output "certificate_domain_validation_options" {
  description = "Records needed to prove domain ownership for each certificate, keyed by domain_name. Use these when zone_id is not supplied."
  value       = { for k, m in module.acm : k => m.acm_certificate_domain_validation_options }
}
