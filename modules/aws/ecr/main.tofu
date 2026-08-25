locals {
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

data "aws_iam_role" "terraform" {
  name = "Terraform"
}

module "ecr_repository" {
  for_each = var.repositories
  source = "terraform-aws-modules/ecr/aws"
  version = var.aws_ecr_module_version
  region = var.aws_region_name
  repository_name = each.value
  repository_read_write_access_arns = [data.aws_iam_role.terraform.arn]
  repository_encryption_type = var.encryption_type
  repository_image_scan_on_push = var.scan_pushed_images
  repository_image_tag_mutability = "IMMUTABLE_WITH_EXCLUSION"
  repository_image_tag_mutability_exclusion_filter = [
    {
      filter      = "latest*"
      filter_type = "WILDCARD"
    }
  ]
  repository_lifecycle_policy = jsonencode(local.ecr_repository_lifecycle_policy)
}
