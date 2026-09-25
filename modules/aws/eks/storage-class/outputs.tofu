output "storage_class_name" {
  description = "Name to use as storageClassName on PVCs."
  value       = kubernetes_storage_class_v1.this.metadata[0].name
}
