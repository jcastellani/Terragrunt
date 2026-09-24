# ------------------------------------------------------------------------------------------------
# IngressClass for EKS Auto Mode's built-in ALB support.
#
# Auto Mode runs the load balancer controller itself but doesn't create an IngressClass, so
# Ingresses with ingressClassName = var.name get no ALB until this exists. ALB-wide settings
# (scheme, certificates) live on the IngressClassParams the class points at.
# ------------------------------------------------------------------------------------------------
resource "kubernetes_manifest" "params" {
  manifest = {
    apiVersion = "eks.amazonaws.com/v1"
    kind       = "IngressClassParams"
    metadata = {
      name = var.name
    }
    spec = {
      scheme = var.scheme
      # The ALB picks the right certificate per request by SNI, so one list covers every host.
      certificateARNs = var.certificate_arns
    }
  }
}

resource "kubernetes_ingress_class_v1" "this" {
  metadata {
    name = var.name
  }

  spec {
    controller = "eks.amazonaws.com/alb"
    parameters {
      api_group = "eks.amazonaws.com"
      kind      = "IngressClassParams"
      name      = kubernetes_manifest.params.manifest.metadata.name
    }
  }
}
