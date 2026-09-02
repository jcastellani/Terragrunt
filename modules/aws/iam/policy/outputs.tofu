output "policy_arns" {
  value = {for k, m in module.policy : k => m.arn}
}
