output "secrets" {
  description = "Created Secrets, keyed by \"<namespace>/<name>\", with their keys (not values)."
  value = {
    for name, s in kubernetes_secret_v1.this : "${s.metadata[0].namespace}/${name}" => {
      name      = name
      namespace = s.metadata[0].namespace
      keys      = sort(keys(var.secrets[name].data))
    }
  }
}

output "namespaces" {
  description = "Namespaces this module created."
  value       = [for n in kubernetes_namespace_v1.this : n.metadata[0].name]
}
