output "ingress_class_name" {
  description = "Name to use as ingressClassName on Ingresses."
  value       = kubernetes_ingress_class_v1.this.metadata[0].name
}

output "certificate_arns" {
  value = var.certificate_arns
}
