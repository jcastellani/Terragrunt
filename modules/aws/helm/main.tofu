data "aws_iam_policy_document" "assume_pod_role" {
  count = var.create_pod_identity_association ? 1 : 0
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
  count              = var.create_pod_identity_association ? 1 : 0
  name               = var.pod_identity_role_name
  assume_role_policy = data.aws_iam_policy_document.assume_pod_role[0].json
  tags               = var.tags
}


data "aws_iam_policy_document" "pod_policy" {
  count = var.create_pod_identity_association ? 1 : 0
  dynamic "statement" {
    for_each = var.pod_identity_policies
    content {
      effect    = statement.value.effect
      actions   = statement.value.actions
      resources = statement.value.resources
    }
  }
}

resource "aws_iam_role_policy" "pod_role_policy" {
  count  = var.create_pod_identity_association ? 1 : 0
  role   = aws_iam_role.pod_role[0].name
  policy = data.aws_iam_policy_document.pod_policy[0].json
}

resource "aws_eks_pod_identity_association" "this" {
  count           = var.create_pod_identity_association ? 1 : 0
  cluster_name    = var.cluster_name
  namespace       = var.namespace
  role_arn        = aws_iam_role.pod_role[0].arn
  service_account = var.service_account_name
}

resource "helm_release" "this" {
  name             = var.release_name
  chart            = var.chart_name
  repository       = var.chart_repository
  version          = var.chart_version
  create_namespace = var.namespace != "default"
  namespace        = var.namespace
  values           = [var.values_as_yaml]

  # Pod identity credentials are only injected at pod creation, so the association must exist
  # before the chart's pods start.
  depends_on = [aws_eks_pod_identity_association.this]
}

