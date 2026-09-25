output "node_pool_names" {
  description = "Names of the created NodePools."
  value       = keys(kubernetes_manifest.node_pool)
}

output "node_class_names" {
  description = "Names of the created NodeClasses."
  value       = keys(kubernetes_manifest.node_class)
}
