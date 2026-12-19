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

data "aws_iam_policy_document" "global_s3_reader" {
  statement {
    effect = "Allow"
    actions = [
      "s3:get*",
      "s3:List*"
    ]
    resources = ["*"]
  }
}
