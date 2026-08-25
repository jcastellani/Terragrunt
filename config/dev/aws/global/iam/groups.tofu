resource "aws_iam_group" "admins" {
  name = "admins"
}

# data "aws_iam_policy" "admin_no_billing" {
#   name = "AdminNoBilling"
# }

resource "aws_iam_group_policy_attachment" "admins_policy" {
  group = aws_iam_group.admins.name
  policy_arn = aws_iam_policy.admin_no_billing.arn
}
