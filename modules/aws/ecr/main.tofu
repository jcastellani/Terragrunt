locals {
  # AWS rejects IMMUTABLE_WITH_EXCLUSION with no filters.
  tag_mutability = {
    for name, repo in var.repositories :
    name => length(repo.mutable_tags) > 0 ? "IMMUTABLE_WITH_EXCLUSION" : "IMMUTABLE"
  }
  tag_mutability_exclusion_filters = {
    for name, repo in var.repositories : name => [
      for tag in repo.mutable_tags : {
        filter      = tag
        filter_type = "WILDCARD"
      }
    ]
  }

  ecr_repository_lifecycle_policy = {
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images older than 14 days to keep the registry clean and satisfy length requirements"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 14
        }
        action = {
          type = "expire"
        }
      }
    ]
  }
}

module "ecr_repository" {
  for_each = var.repositories
  source   = "terraform-aws-modules/ecr/aws"
  repository_name                                  = each.key
  repository_read_write_access_arns                = each.value.read_write_arns
  repository_encryption_type                       = each.value.encryption_type
  repository_image_scan_on_push                    = each.value.scan_on_push
  repository_image_tag_mutability                  = local.tag_mutability[each.key]
  repository_image_tag_mutability_exclusion_filter  = local.tag_mutability_exclusion_filters[each.key]
  repository_lifecycle_policy                      = jsonencode(local.ecr_repository_lifecycle_policy)
}
