# Plan-only, mocked-provider tests.
#
#   cd modules/aws/eks/storage-class && tofu init -backend=false && tofu test

mock_provider "kubernetes" {}

run "defaults" {
  command = plan

  assert {
    condition     = kubernetes_storage_class_v1.this.storage_provisioner == "ebs.csi.eks.amazonaws.com"
    error_message = "Auto Mode only provisions volumes for ebs.csi.eks.amazonaws.com."
  }
  assert {
    condition     = kubernetes_storage_class_v1.this.metadata[0].annotations["storageclass.kubernetes.io/is-default-class"] == "true"
    error_message = "Should be the default class by default."
  }
  assert {
    condition     = kubernetes_storage_class_v1.this.parameters["type"] == "gp3" && kubernetes_storage_class_v1.this.parameters["encrypted"] == "true"
    error_message = "Should be encrypted gp3 by default."
  }
  assert {
    condition     = kubernetes_storage_class_v1.this.volume_binding_mode == "WaitForFirstConsumer"
    error_message = "EBS volumes are zonal, so binding must wait for the pod."
  }
}

run "not_default" {
  command = plan

  variables {
    is_default     = false
    reclaim_policy = "Retain"
  }

  assert {
    condition     = kubernetes_storage_class_v1.this.metadata[0].annotations["storageclass.kubernetes.io/is-default-class"] == "false"
    error_message = "is_default = false should be reflected in the annotation."
  }
  assert {
    condition     = kubernetes_storage_class_v1.this.reclaim_policy == "Retain"
    error_message = "reclaim_policy should pass through."
  }
}

run "invalid_reclaim_policy_is_rejected" {
  command = plan

  variables {
    reclaim_policy = "Recycle"
  }

  expect_failures = [var.reclaim_policy]
}
