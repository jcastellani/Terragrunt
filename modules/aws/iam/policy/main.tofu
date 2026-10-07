module "policy" {
  source   = "terraform-aws-modules/iam/aws//modules/iam-policy"
  version  = "5.48.0"
  for_each = var.policies

  name   = each.key
  description = coalesce(each.value.description, each.key)
  path = coalesce(each.value.path, "/")
  policy = each.value.policy
  tags = merge(var.tags, try(each.value.tags, {}))
}
