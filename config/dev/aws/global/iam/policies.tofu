data "aws_iam_policy_document" "admin_no_billing" {
  statement {
    actions = ["*"]
    effect = "Allow"
    resources = ["*"]
  }
  statement {
    actions = ["billing:*"]
    effect = "Deny"
    resources = ["*"]
  }
}

resource "aws_iam_policy" "admin_no_billing" {
  name = "AdminNoBilling"
  policy = data.aws_iam_policy_document.admin_no_billing.json
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "ecr_admin" {
  statement {
    actions = [
      "ecr:*"
    ]
    effect = "Allow"
    resources = ["*"]
  }
}

resource "aws_iam_policy" "ecr_admin" {
  name = "ECRAdmin"
  policy = data.aws_iam_policy_document.ecr_admin.json
}
