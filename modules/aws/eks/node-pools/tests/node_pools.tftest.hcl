# Plan-only, mocked-provider tests of the rendered manifests.
#
#   cd modules/aws/eks/node-pools && tofu init -backend=false && tofu test

mock_provider "kubernetes" {}

run "pool_defaults" {
  command = plan

  variables {
    node_pools = [{ name = "graviton" }]
  }

  assert {
    condition     = kubernetes_manifest.node_pool["graviton"].manifest.spec.weight == 10
    error_message = "weight should default to 10."
  }
  assert {
    condition     = kubernetes_manifest.node_pool["graviton"].manifest.spec.template.spec.nodeClassRef.name == "default"
    error_message = "node_class_name should default to the built-in 'default' class."
  }
  assert {
    condition = jsonencode({
      for r in kubernetes_manifest.node_pool["graviton"].manifest.spec.template.spec.requirements : r.key => r.values
      }) == jsonencode({
      "eks.amazonaws.com/instance-category"   = ["c", "m", "r"]
      "eks.amazonaws.com/instance-generation" = ["4"]
      "karpenter.sh/capacity-type"            = ["on-demand"]
      "kubernetes.io/arch"                    = ["arm64"]
      "kubernetes.io/os"                      = ["linux"]
    })
    error_message = "Default requirements are wrong."
  }
}

run "custom_pool_and_class" {
  command = plan

  variables {
    node_classes = [{
      name               = "isolated"
      role               = "ops-auto-node-role"
      subnet_ids         = ["subnet-a", "subnet-b"]
      security_group_ids = ["sg-1"]
    }]
    node_pools = [{
      name            = "spot-amd"
      weight          = 50
      architectures   = ["amd64"]
      capacity_types  = ["spot"]
      node_class_name = "isolated"
    }]
  }

  assert {
    condition     = kubernetes_manifest.node_pool["spot-amd"].manifest.spec.weight == 50
    error_message = "weight override is wrong."
  }
  assert {
    condition     = kubernetes_manifest.node_pool["spot-amd"].manifest.spec.template.spec.nodeClassRef.name == "isolated"
    error_message = "Pool should reference its node class."
  }
  assert {
    condition     = jsonencode(kubernetes_manifest.node_class["isolated"].manifest.spec.subnetSelectorTerms) == jsonencode([{ id = "subnet-a" }, { id = "subnet-b" }])
    error_message = "Subnet selector terms should list subnet_ids."
  }
  assert {
    condition     = kubernetes_manifest.node_class["isolated"].manifest.spec.ephemeralStorage.size == "80Gi"
    error_message = "ephemeral_storage_size should default to 80Gi."
  }
  assert {
    condition     = output.node_pool_names == ["spot-amd"] && output.node_class_names == ["isolated"]
    error_message = "Name outputs are wrong."
  }
}

run "unknown_architecture_is_rejected" {
  command = plan

  variables {
    node_pools = [{ name = "bad", architectures = ["x86"] }]
  }

  expect_failures = [var.node_pools]
}
