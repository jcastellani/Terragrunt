locals {
  # one entry per (group, policy) attachment, keyed "<group>/<policy>"
  group_policy_pairs = merge([
    for gname, g in var.groups : {
      for pname in g.managed_policy_names :
      "${gname}/${pname}" => {
        group  = gname
        policy = pname
      }
    }
  ]...)

  # distinct policy names to resolve to ARNs
  policy_names = toset([for p in local.group_policy_pairs : p.policy])
}

resource "aws_iam_group" "this" {
  for_each = var.groups

  name = each.key
  path = each.value.path
}

data "aws_iam_policy" "this" {
  for_each = local.policy_names

  name = each.value # name lookup resolves both AWS-managed and customer-managed policies
}

resource "aws_iam_group_policy_attachment" "this" {
  for_each = local.group_policy_pairs

  group      = aws_iam_group.this[each.value.group].name
  policy_arn = data.aws_iam_policy.this[each.value.policy].arn
}
