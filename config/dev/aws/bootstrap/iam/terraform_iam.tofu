resource "aws_iam_group" "terraformers" {
  name = "terraformers"
}

data "aws_iam_policy_document" "terraform_policy" {
  statement {
    actions   = ["*"]
    effect    = "Allow"
    resources = ["*"]
  }
  statement {
    actions   = ["billing:*"]
    effect    = "Deny"
    resources = ["*"]
  }
}

resource "aws_iam_policy" "terraform" {
  name   = "Terraform"
  policy = data.aws_iam_policy_document.terraform_policy.json
}

resource "aws_iam_group_policy_attachment" "terraform_group_policy_attachment" {
  group      = aws_iam_group.terraformers.name
  policy_arn = aws_iam_policy.terraform.arn
}

resource "aws_iam_user" "terraform" {
  name          = "terraform"
  force_destroy = false
}

resource "aws_iam_group_membership" "terraform-membership" {
  name = "add-terraform-user-to-terraform-group"
  group = aws_iam_group.terraformers.name
  users = [aws_iam_user.terraform.name]
}

data "aws_ssm_parameter" "terraform_public_key" {
  name = "/dev/user/terraform/public-pgp-key"
}

resource "aws_iam_access_key" "terraform" {
  user = aws_iam_user.terraform.name
  # pgp_key = data.aws_ssm_parameter.terraform_public_key.value
}

resource "aws_ssm_parameter" "terraform_access_key" {
  name  = "/ops/aws/us-east-2/terraform-access-key-id"
  type  = "SecureString"
  value = aws_iam_access_key.terraform.id
  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "terraform_secret_access_key" {
  name  = "/ops/aws/us-east-2/terraform-secret-access-key"
  type  = "SecureString"
  value = aws_iam_access_key.terraform.secret
  lifecycle {
    ignore_changes = [value]
  }
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "terraform_role_trust_policy" {
  statement {
    # TagSession: callers with session tags (e.g. Atlantis's EKS pod identity credentials) pass them
    # on when assuming this role, and that's denied unless the trust policy allows it.
    actions = ["sts:AssumeRole", "sts:TagSession"]
    effect  = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }
}

resource "aws_iam_role" "terraform" {
  name               = "Terraform"
  assume_role_policy = data.aws_iam_policy_document.terraform_role_trust_policy.json
}

resource "aws_iam_role_policy_attachment" "TerraformRolePolicy" {
  role       = aws_iam_role.terraform.name
  policy_arn = aws_iam_policy.terraform.arn
}

data "aws_iam_policy_document" "allow_terraform_group_assume_terraform_role" {
  statement {
    actions   = ["sts:AssumeRole"]
    effect    = "Allow"
    resources = [aws_iam_role.terraform.arn]
  }
}

resource "aws_iam_policy" "allow_assume_terraform_role" {
  name   = "AllowAssumeTerraformRole"
  policy = data.aws_iam_policy_document.allow_terraform_group_assume_terraform_role.json
}

resource "aws_iam_group_policy_attachment" "allow_assume_terraform_role" {
  group      = aws_iam_group.terraformers.name
  policy_arn = aws_iam_policy.allow_assume_terraform_role.arn
}
