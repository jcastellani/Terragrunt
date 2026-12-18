# Creates IAM artifacts for use with Terraform/Terragrunt

data "aws_caller_identity" "current" {}

# Start with IAM group & user
resource "aws_iam_group" "terraformers" {
  name = "Terraformers"
}

resource "aws_iam_user" "terraform" {
  name          = "terraform"
  force_destroy = false
}

# Create an access key for the "terraform" user and store it in SSM
resource "aws_iam_access_key" "terraform" {
  user = aws_iam_user.terraform.name
}

resource "aws_ssm_parameter" "terraform_access_key" {
  name  = "/ops/aws/us-east-2/terraform-access-key-id"
  type  = "SecureString"
  value = aws_iam_access_key.terraform.id
  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "terraform_secret_key" {
  name  = "/ops/aws/us-east-2/terraform-secret-access-key"
  type  = "SecureString"
  value = aws_iam_access_key.terraform.secret
  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_iam_group_membership" "terraform-membership" {
  name = "add-terraform-user-to-terraform-group"
  group = aws_iam_group.terraformers.name
  users = [aws_iam_user.terraform.name]
}

# Next create the (assumable) role including trust policy and access permissions
data "aws_iam_policy_document" "terraform_role_trust_policy" {
  statement {
    # TagSession: callers with session tags (e.g. Atlantis's EKS pod identity credentials) pass them
    # on when assuming this role, and that's denied unless the trust policy allows it.
    actions = ["sts:AssumeRole", "sts:TagSession"]
    effect  = "Allow"

    # IAM groups can't be principals in a trust policy. Trusting the account root delegates the
    # decision to IAM policies: the Terraformers group is granted sts:AssumeRole on this role by
    # the allow_assume_terraform_role policy below.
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

data "aws_iam_policy_document" "terraform_access" {
  statement {
    effect = "Allow"
    actions = ["*"]
    resources = ["*"]
  }
  statement {
    effect = "Deny"
    actions = ["billing:*"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "terraform_access" {
  role = aws_iam_role.terraform.id
  name = "TerraformAccess"
  policy = data.aws_iam_policy_document.terraform_access.json
}

# Create a policy for the IAM group allowing members to assume the Terraform role
data "aws_iam_policy_document" "allow_assume_terraform_role" {
  statement {
    effect = "Allow"
    actions = ["sts:AssumeRole"]
    resources = [aws_iam_role.terraform.arn]
  }
}

resource "aws_iam_group_policy" "allow_assume_terraform_role" {
  group = aws_iam_group.terraformers.name
  name = "AllowAssumeTerraformRole"
  policy = data.aws_iam_policy_document.allow_assume_terraform_role.json
}
