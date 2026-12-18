# Plan-only, mocked-provider tests.
#
#   cd modules/aws/iam/group && tofu init -backend=false && tofu test

mock_provider "aws" {
  mock_data "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::aws:policy/Mock"
    }
  }
}

run "groups_and_policy_attachments" {
  command = plan

  variables {
    groups = {
      admins = {
        managed_policy_names = ["AdministratorAccess", "IAMUserChangePassword"]
      }
      readers = {
        managed_policy_names = ["ReadOnlyAccess", "IAMUserChangePassword"]
        path                 = "/people/"
      }
      empty = {}
    }
  }

  assert {
    condition     = toset(keys(aws_iam_group.this)) == toset(["admins", "readers", "empty"])
    error_message = "One group per map entry."
  }
  assert {
    condition     = aws_iam_group.this["readers"].path == "/people/" && aws_iam_group.this["admins"].path == "/"
    error_message = "path should default to / and be overridable."
  }
  assert {
    condition = toset(keys(aws_iam_group_policy_attachment.this)) == toset([
      "admins/AdministratorAccess",
      "admins/IAMUserChangePassword",
      "readers/ReadOnlyAccess",
      "readers/IAMUserChangePassword",
    ])
    error_message = "One attachment per (group, policy) pair, keyed <group>/<policy>."
  }
  assert {
    condition     = local.policy_names == toset(["AdministratorAccess", "IAMUserChangePassword", "ReadOnlyAccess"])
    error_message = "A policy shared by several groups should only be looked up once."
  }
  assert {
    condition     = aws_iam_group_policy_attachment.this["readers/ReadOnlyAccess"].group == "readers"
    error_message = "Attachment should target its own group."
  }
}

run "no_groups" {
  command = plan

  variables {
    groups = {}
  }

  assert {
    condition     = length(aws_iam_group.this) == 0 && length(aws_iam_group_policy_attachment.this) == 0
    error_message = "No groups = nothing created."
  }
}

run "outputs" {
  command = plan

  variables {
    groups = {
      readers = { managed_policy_names = ["ReadOnlyAccess"] }
      admins  = { managed_policy_names = ["ReadOnlyAccess", "AdministratorAccess"] }
    }
  }

  assert {
    condition     = tomap(output.group_names) == tomap({ readers = "readers", admins = "admins" })
    error_message = "group_names should map each key to its group name."
  }
  assert {
    condition     = toset(keys(output.group_arns)) == toset(["readers", "admins"])
    error_message = "group_arns should be keyed by group name."
  }
  assert {
    condition     = toset(keys(output.policy_arns)) == toset(["ReadOnlyAccess", "AdministratorAccess"])
    error_message = "policy_arns should have one entry per distinct policy name."
  }
  assert {
    condition     = output.policy_arns["ReadOnlyAccess"] == data.aws_iam_policy.this["ReadOnlyAccess"].arn
    error_message = "policy_arns should map each name to its looked-up ARN."
  }
  assert {
    condition     = aws_iam_group_policy_attachment.this["admins/ReadOnlyAccess"].policy_arn == output.policy_arns["ReadOnlyAccess"]
    error_message = "Attachments should use the looked-up ARN."
  }
}
