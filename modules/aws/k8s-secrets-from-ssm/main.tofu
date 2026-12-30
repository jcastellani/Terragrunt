# ------------------------------------------------------------------------------------------------
# Kubernetes Secrets filled from SSM Parameter Store, read at plan/apply time by whoever runs
# OpenTofu (no in-cluster operator). Values are copied on apply only: after changing a parameter
# in SSM, re-apply to update the Secret. The values are stored in this module's state.
# ------------------------------------------------------------------------------------------------
locals {
  # One entry per (Secret, key) pair, so each parameter is read once.
  parameters = merge([
    for secret_name, s in var.secrets : {
      for key, parameter in s.data : "${s.namespace}/${secret_name}/${key}" => parameter
    }
  ]...)
}

data "aws_ssm_parameter" "this" {
  for_each        = local.parameters
  name            = each.value
  with_decryption = true
}

# Only set namespaces nothing else owns: destroying this module deletes them and everything in them.
resource "kubernetes_namespace_v1" "this" {
  for_each = toset(var.namespaces)
  metadata {
    name = each.value
  }
}

resource "kubernetes_secret_v1" "this" {
  for_each = var.secrets

  metadata {
    name      = each.key
    namespace = each.value.namespace
    labels    = each.value.labels
  }
  type = each.value.type
  data = {
    for key, _ in each.value.data :
    key => data.aws_ssm_parameter.this["${each.value.namespace}/${each.key}/${key}"].value
  }

  depends_on = [kubernetes_namespace_v1.this]
}
