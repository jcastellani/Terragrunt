# Plan-only, mocked-provider tests.
#
#   cd modules/aws/eks/alb-ingress-class && tofu init -backend=false && tofu test

mock_provider "kubernetes" {}

variables {
  name   = "alb"
  scheme = "internet-facing"
  certificate_arns = [
    "arn:aws:acm:us-east-2:123456789012:certificate/one",
    "arn:aws:acm:us-east-2:123456789012:certificate/two",
  ]
}

run "class_points_at_its_params" {
  command = plan

  assert {
    condition     = kubernetes_ingress_class_v1.this.spec[0].controller == "eks.amazonaws.com/alb"
    error_message = "Auto Mode only reconciles Ingresses whose class uses the eks.amazonaws.com/alb controller."
  }
  assert {
    condition = (
      kubernetes_ingress_class_v1.this.spec[0].parameters[0].api_group == "eks.amazonaws.com" &&
      kubernetes_ingress_class_v1.this.spec[0].parameters[0].kind == "IngressClassParams" &&
      kubernetes_ingress_class_v1.this.spec[0].parameters[0].name == "alb"
    )
    error_message = "IngressClass should reference the IngressClassParams of the same name."
  }
  assert {
    condition     = kubernetes_manifest.params.manifest.apiVersion == "eks.amazonaws.com/v1" && kubernetes_manifest.params.manifest.kind == "IngressClassParams"
    error_message = "Params should be an eks.amazonaws.com/v1 IngressClassParams."
  }
  assert {
    condition     = output.ingress_class_name == "alb"
    error_message = "ingress_class_name output should be the class name."
  }
}

run "scheme_and_certificates_pass_through" {
  command = plan

  variables {
    scheme = "internal"
  }

  assert {
    condition     = kubernetes_manifest.params.manifest.spec.scheme == "internal"
    error_message = "scheme should be set on the IngressClassParams."
  }
  assert {
    condition     = length(kubernetes_manifest.params.manifest.spec.certificateARNs) == 2 && output.certificate_arns == tolist(var.certificate_arns)
    error_message = "Every certificate ARN should be on the params (the ALB picks one per host by SNI)."
  }
}
