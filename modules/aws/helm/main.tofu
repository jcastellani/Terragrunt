data "aws_iam_policy_document" "assume_pod_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
    actions = [
      "sts:AssumeRole",
      "sts:TagSession"
    ]
  }
}

resource "aws_iam_role" "pod_role" {
  name = var.pod_identity_role_name
  assume_role_policy = data.aws_iam_policy_document.assume_pod_role.json
  tags = var.tags
}


data "aws_iam_policy_document" "pod_policy" {
  dynamic "statement" {
    for_each = var.pod_identity_policies
    content {
      effect    = statement.value.effect
      actions   = statement.value.actions
      resources = statement.value.resources
    }
  }
}

resource "aws_eks_pod_identity_association" "this" {
  cluster_name    = var.cluster_name
  namespace       = var.namespace
  role_arn        = aws_iam_role.pod_role.arn
  service_account = var.service_account_name
}

resource "helm_release" "external_dns" {
  name = var.release_name
  chart = var.chart_name
  repository = var.chart_repository
  version = var.chart_version

  create_namespace = var.namespace != "default"
  namespace = var.namespace

  values = [var.values_as_yaml]
}
