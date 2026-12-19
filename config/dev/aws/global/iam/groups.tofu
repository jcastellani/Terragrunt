# Do NOT manage the "Terraformers" group from here. It is handled by config/dev/bootstrap.

resource "aws_iam_group" "admins" {
  name = "Admins"
}

resource "aws_iam_group_policy_attachment" "admin_access" {
  group      = aws_iam_group.admins.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

resource "aws_iam_group" "admins_without_billing" {
  name = "AdminsWithoutBilling"
}

resource "aws_iam_group_policy" "admin_no_billing" {
  name   = "AdminNoBilling"
  group  = aws_iam_group.admins_without_billing.name
  policy = data.aws_iam_policy_document.admin_no_billing.json
}

resource "aws_iam_group" "global_s3_readers" {
  name = "GlobalS3Readers"
}

resource "aws_iam_group_policy" "global_s3_readers" {
  name   = "GlobalS3Reader"
  group  = aws_iam_group.global_s3_readers.name
  policy = data.aws_iam_policy_document.global_s3_reader.json
}
