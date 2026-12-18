# Plan-only, mocked-provider tests.
#
#   cd modules/aws/iam/user && tofu init -backend=false && tofu test

# Resources toggled with lifecycle { enabled } are single objects, or null when disabled.
mock_provider "aws" {}

variables {
  username = "jdoe"
}

run "minimal_user" {
  command = plan

  assert {
    condition     = aws_iam_user.this.name == "jdoe"
    error_message = "User should be named after username."
  }
  assert {
    condition     = aws_ssm_parameter.access_key_id == null && aws_ssm_parameter.access_key_secret == null
    error_message = "No SSM parameters unless their names are set."
  }
  assert {
    condition     = aws_iam_user_login_profile.this == null
    error_message = "No console login unless enable_console_access."
  }
  assert {
    condition     = length(aws_iam_group_membership.this) == 0
    error_message = "No group memberships by default."
  }
}

run "keys_in_ssm_console_access_and_groups" {
  command = plan

  variables {
    create_api_key             = true
    access_key_id_ssm_name     = "/iam/jdoe/access_key_id"
    secret_access_key_ssm_name = "/iam/jdoe/secret_access_key"
    enable_console_access      = true
    groups                     = ["admins", "readers"]
  }

  assert {
    condition     = aws_ssm_parameter.access_key_id.name == "/iam/jdoe/access_key_id" && aws_ssm_parameter.access_key_id.type == "String"
    error_message = "Access key ID parameter is wrong."
  }
  assert {
    condition     = aws_ssm_parameter.access_key_secret.type == "SecureString"
    error_message = "The secret access key must be stored as a SecureString."
  }
  assert {
    condition     = aws_iam_user_login_profile.this.password_reset_required
    error_message = "Console users must reset their initial password."
  }
  assert {
    condition     = toset(keys(aws_iam_group_membership.this)) == toset(["admins", "readers"])
    error_message = "One membership per group."
  }
}

run "no_access_key_unless_requested" {
  command = plan

  variables {
    access_key_id_ssm_name     = "/iam/jdoe/access_key_id"
    secret_access_key_ssm_name = "/iam/jdoe/secret_access_key"
  }

  assert {
    condition     = aws_ssm_parameter.access_key_id == null && aws_ssm_parameter.access_key_secret == null
    error_message = "No SSM parameters without an access key to store, even if their names are set."
  }
  assert {
    condition     = aws_iam_access_key.this == null
    error_message = "No access key should be created unless create_api_key = true."
  }
}

run "access_key_when_requested" {
  command = plan

  variables {
    create_api_key = true
  }

  assert {
    condition     = aws_iam_access_key.this.user == "jdoe"
    error_message = "The access key should belong to the user."
  }
}

run "outputs" {
  command = plan

  override_resource {
    target = aws_iam_user.this
    values = {
      arn       = "arn:aws:iam::123456789012:user/jdoe"
      id        = "jdoe"
      unique_id = "AIDAMOCK"
    }
  }

  assert {
    condition     = output.name == "jdoe" && output.arn == "arn:aws:iam::123456789012:user/jdoe"
    error_message = "name and arn outputs are wrong."
  }
  assert {
    condition     = output.id == "jdoe"
    error_message = "id output should be the user's ID, not its ARN."
  }
}
