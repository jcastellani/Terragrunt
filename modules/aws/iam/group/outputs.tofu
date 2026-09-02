output "group_names" {
  description = "Created IAM group names, keyed by group name."
  value       = { for k, g in aws_iam_group.this : k => g.name }
}

output "group_arns" {
  description = "Created IAM group ARNs, keyed by group name."
  value       = { for k, g in aws_iam_group.this : k => g.arn }
}

output "policy_arns" {
  description = "Resolved ARNs for each referenced policy name."
  value       = { for k, p in data.aws_iam_policy.this : k => p.arn }
}
