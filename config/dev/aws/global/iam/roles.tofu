data "aws_iam_user" "atlantis" {
  user_name = "atlantis"
}

data "aws_iam_policy_document" "atlantis_role_trust_policy" {
  statement {
    actions = ["sts:AssumeRole"]
    effect = "Allow"
    principals {
      identifiers = [data.aws_iam_user.atlantis.arn]
      type = "AWS"
    }
  }
}

resource "aws_iam_role" "atlantis" {
  name = "Atlantis"
  assume_role_policy = data.aws_iam_policy_document.atlantis_role_trust_policy.json
}

resource "aws_iam_role_policy_attachment" "global_read" {
  role = aws_iam_role.atlantis.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy_attachment" "ecr_admin_attachment" {
  role = aws_iam_role.atlantis.name
  policy_arn = aws_iam_policy.ecr_admin.arn
}

locals {
  allowed_sub = [for branch in local.trusted_github_branches : "${local.sub_prefix}:ref:refs/heads/${branch}"]
  # FIXME: find a better place for these values
  github_owner         = "jcastellani"
  github_owner_id      = "2117600"
  github_repository    = "basic-rest-api"
  github_repository_id = "1498439397"
  oidc_host   = "token.actions.githubusercontent.com"
  sub_prefix  = "repo:${local.github_owner}@${local.github_owner_id}/${local.github_repository}@${local.github_repository_id}"
  # GitHub Actions CI builds for the following branches can assume the GitHubActions role and push built images to ECR.
  # Builds for other branches are not allowed to be pushed at this time.
  trusted_github_branches      = ["latest", "main", "development", "test"]
}

data "aws_iam_policy_document" "github_actions_trust_policy" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    effect  = "Allow"
    principals {
      identifiers = [aws_iam_openid_connect_provider.github.arn]
      type        = "Federated"
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
    # Only these branches of the basic-rest-api repo may assume the role.
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = local.allowed_sub
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name               = "GitHubActions"
  assume_role_policy = data.aws_iam_policy_document.github_actions_trust_policy.json
}

resource "aws_iam_role_policy_attachment" "github_actions_read_only" {
  role       = aws_iam_role.github_actions.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy_attachment" "github_actions_ecr_admin" {
  role       = aws_iam_role.github_actions.name
  policy_arn = aws_iam_policy.ecr_admin.arn
}

output "github_actions_role_arn" {
  value = aws_iam_role.github_actions.arn
}
