locals {
  # Admin access at the K8S (not AWS/EKS) level is granted here
  cluster_admins = [
    "arn:aws:iam::508471420176:user/jonathan"
  ]
  cluster_name           = "ops"
  endpoint_public_access = true
  kubernetes_version     = "1.36"
}
