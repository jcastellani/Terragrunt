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
