# Plan-only, mocked-provider tests.
#
#   cd modules/aws/iam/policy && tofu init -backend=false && tofu test

mock_provider "aws" {}

variables {
  policies = {
    ReadBuckets = {
      description = "Read the app buckets"
      path        = "/app/"
      policy      = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"s3:GetObject\",\"Resource\":\"*\"}]}"
      tags        = { Team = "app", Env = "override" }
    }
    Minimal = {
      policy = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  tags = { Env = "dev", Owner = "platform" }
}

run "one_policy_per_entry" {
  command = plan

  assert {
    condition     = toset(keys(module.policy)) == toset(["ReadBuckets", "Minimal"])
    error_message = "One policy per map entry."
  }
  assert {
    condition     = toset(keys(output.policy_arns)) == toset(["ReadBuckets", "Minimal"])
    error_message = "policy_arns should be keyed by policy name."
  }
}

run "optional_fields_default" {
  command = plan

  assert {
    condition     = module.policy["Minimal"].name == "Minimal" && module.policy["Minimal"].path == "/"
    error_message = "Name comes from the map key; path defaults to /."
  }
  assert {
    condition     = module.policy["Minimal"].description == "Minimal"
    error_message = "description should default to the policy name."
  }
  assert {
    condition     = module.policy["ReadBuckets"].path == "/app/" && module.policy["ReadBuckets"].description == "Read the app buckets"
    error_message = "path and description should be overridable."
  }
}

run "no_policies" {
  command = plan

  variables {
    policies = {}
  }

  assert {
    condition     = length(module.policy) == 0 && length(output.policy_arns) == 0
    error_message = "No policies = nothing created."
  }
}
