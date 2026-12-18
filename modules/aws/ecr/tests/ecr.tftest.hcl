# Plan-only, mocked-provider tests.
#
#   cd modules/aws/ecr && tofu init -backend=false && tofu test

mock_provider "aws" {
  # The registry module feeds this into aws_ecr_repository_policy, which validates it as JSON.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

run "one_repository_per_name" {
  command = plan

  variables {
    repositories = {
      "atlantis" = {}
      "app/api"  = {}
    }
  }

  assert {
    condition     = toset(keys(module.ecr_repository)) == toset(["atlantis", "app/api"])
    error_message = "One repository module instance per name."
  }
  assert {
    condition     = module.ecr_repository["app/api"].repository_name == "app/api"
    error_message = "Repository should be named after its map key."
  }
}

run "lifecycle_policy_expires_untagged_images" {
  command = plan

  variables {
    repositories = { "atlantis" = {} }
  }

  assert {
    condition     = length(local.ecr_repository_lifecycle_policy.rules) == 1
    error_message = "Expected exactly one lifecycle rule."
  }
  assert {
    condition = (
      local.ecr_repository_lifecycle_policy.rules[0].selection.tagStatus == "untagged" &&
      local.ecr_repository_lifecycle_policy.rules[0].selection.countType == "sinceImagePushed" &&
      local.ecr_repository_lifecycle_policy.rules[0].selection.countNumber == 14 &&
      local.ecr_repository_lifecycle_policy.rules[0].action.type == "expire"
    )
    error_message = "Untagged images should expire 14 days after push; tagged images must never be selected."
  }
}

run "no_repositories" {
  command = plan

  variables {
    repositories = {}
  }

  assert {
    condition     = length(module.ecr_repository) == 0
    error_message = "No names = no repositories."
  }
}

run "mutable_tags_become_wildcard_exclusion_filters" {
  command = plan

  variables {
    repositories = {
      "default"       = {}
      "custom"        = { mutable_tags = ["main", "dev-*"] }
      "all_immutable" = { mutable_tags = [] }
    }
  }

  assert {
    condition = local.tag_mutability_exclusion_filters["default"] == [
      { filter = "latest", filter_type = "WILDCARD" },
    ]
    error_message = "By default only the latest tag should be mutable."
  }
  assert {
    condition = local.tag_mutability_exclusion_filters["custom"] == [
      { filter = "main", filter_type = "WILDCARD" },
      { filter = "dev-*", filter_type = "WILDCARD" },
    ]
    error_message = "Each mutable tag should become one WILDCARD exclusion filter, in order."
  }
  assert {
    condition     = local.tag_mutability["custom"] == "IMMUTABLE_WITH_EXCLUSION"
    error_message = "Repositories with mutable tags should use IMMUTABLE_WITH_EXCLUSION."
  }
  assert {
    condition     = local.tag_mutability["all_immutable"] == "IMMUTABLE" && length(local.tag_mutability_exclusion_filters["all_immutable"]) == 0
    error_message = "An empty mutable_tags list should make every tag immutable, with no filters."
  }
}
