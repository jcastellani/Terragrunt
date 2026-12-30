# ------------------------------------------------------------------------------------------------
# EKS cluster running in Auto Mode.
#
# Auto Mode replaces self-managed/managed node groups, cluster autoscaler, the EBS/EFS CSI
# drivers, and the AWS Load Balancer Controller with AWS-managed equivalents. You just point it
# at subnets and a node IAM role, and turn on the node pools you want.
# ------------------------------------------------------------------------------------------------
resource "aws_eks_cluster" "this" {
  name     = var.cluster_name
  role_arn = aws_iam_role.cluster.arn
  version  = var.kubernetes_version

  # Auto Mode manages its own default add-ons (CoreDNS, kube-proxy, VPC CNI equivalents),
  # so self-managed add-on bootstrapping must be disabled.
  bootstrap_self_managed_addons = false

  vpc_config {
    subnet_ids              = var.subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = var.endpoint_public_access
    public_access_cidrs     = var.public_access_cidrs
  }

  # API-only auth mode is required to use EKS access entries (below) instead of aws-auth ConfigMap.
  # No automatic entry for the cluster creator: var.admin_principal_arns is the one list of admins.
  # With it on, creating the cluster as a principal that's also in that list fails with
  # ResourceInUseException, since EKS has already made that principal's entry.
  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = false
  }

  # Turns Auto Mode on and tells it which built-in node pools to run and which IAM role
  # to launch nodes with. "general-purpose" and "system" are AWS-managed node pool presets.
  compute_config {
    enabled       = true
    node_pools    = var.node_pools
    node_role_arn = aws_iam_role.node.arn
  }

  kubernetes_network_config {
    elastic_load_balancing {
      enabled = true
    }
  }

  storage_config {
    block_storage {
      enabled = true
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.cluster_policy,
    aws_iam_role_policy_attachment.cluster_compute_policy,
    aws_iam_role_policy_attachment.cluster_block_storage_policy,
    aws_iam_role_policy_attachment.cluster_load_balancing_policy,
    aws_iam_role_policy_attachment.cluster_networking_policy,
  ]

  tags = var.tags
}

# Grant an additional IAM principal (e.g. a CI role or a human admin) cluster-admin access
# via an EKS access entry, since Auto Mode clusters use API auth mode rather than aws-auth.
resource "aws_eks_access_entry" "admin" {
  for_each      = toset(var.admin_principal_arns)
  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value

  # A replaced cluster takes its access entries with it, but the name (the only input here) stays
  # the same, so without this the old entry would linger in state and never be recreated.
  # created_at is unknown during a replacement and fixed otherwise, so tag updates don't trigger it.
  lifecycle {
    replace_triggered_by = [aws_eks_cluster.this.created_at]
  }
}

resource "aws_eks_access_policy_association" "admin" {
  for_each      = toset(var.admin_principal_arns)
  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.admin]

  # Recreated with its access entry (see above).
  lifecycle {
    replace_triggered_by = [aws_eks_access_entry.admin[each.key]]
  }
}
