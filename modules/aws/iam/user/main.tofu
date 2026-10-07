resource "aws_iam_user" "this" {
  name = var.username
  path = "/"
}

resource "aws_iam_access_key" "this" {
  user     = aws_iam_user.this.name
  lifecycle {
    enabled = var.create_api_key
  }
}

resource "aws_ssm_parameter" "access_key_id" {
  name     = var.access_key_id_ssm_name
  type     = "String"
  value    = aws_iam_access_key.this.id
  lifecycle {
    enabled = var.create_api_key && var.access_key_id_ssm_name != null
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "access_key_secret" {
  name     = var.secret_access_key_ssm_name
  type     = "SecureString"
  value    = aws_iam_access_key.this.secret
  lifecycle {
    enabled = var.create_api_key && var.secret_access_key_ssm_name != null
    ignore_changes = [value]
  }
}

resource "aws_iam_user_login_profile" "this" {
  user            = aws_iam_user.this.name
  password_length = 15
  # pgp_key                     = var.pgp_key
  password_reset_required = true
  lifecycle {
    enabled = var.enable_console_access
  }

}

resource "aws_iam_group_membership" "this" {
  for_each = var.groups
  name     = "${var.username}-group-attachment"
  group    = each.value
  users    = [aws_iam_user.this.name]
}
