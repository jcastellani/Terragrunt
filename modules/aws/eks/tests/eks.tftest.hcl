# Plan-only, mocked-provider tests.
#
#   cd modules/aws/eks && tofu init -backend=false && tofu test

mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock"
    }
  }
  mock_resource "aws_eks_cluster" {
    defaults = {
      certificate_authority = [{ data = "bW9jaw==" }]
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{}"
    }
  }
}

variables {
  aws_region   = "us-east-2"
  cluster_name = "ops"
  subnet_ids   = ["subnet-a", "subnet-b"]
}

run "auto_mode_cluster" {
  command = plan

  assert {
    condition     = one(aws_eks_cluster.this.compute_config).enabled
    error_message = "Auto Mode must be enabled."
  }
  assert {
    condition     = toset(one(aws_eks_cluster.this.compute_config).node_pools) == toset(["general-purpose", "system"])
    error_message = "Default built-in node pools are wrong."
  }
  assert {
    condition     = one(aws_eks_cluster.this.access_config).authentication_mode == "API"
    error_message = "Access entries need API authentication mode."
  }
  assert {
    condition     = !aws_eks_cluster.this.bootstrap_self_managed_addons
    error_message = "Auto Mode requires self-managed add-on bootstrapping off."
  }
  assert {
    condition     = aws_iam_role.cluster.name == "ops-cluster-role" && aws_iam_role.node.name == "ops-auto-node-role"
    error_message = "IAM role names are wrong."
  }
  assert {
    condition     = length(aws_eks_access_entry.admin) == 0
    error_message = "No admin access entries by default."
  }
  assert {
    condition     = output.configure_kubectl == "aws eks update-kubeconfig --name ops --region us-east-2"
    error_message = "configure_kubectl output is wrong."
  }
}

run "admin_principals" {
  command = plan

  variables {
    admin_principal_arns = ["arn:aws:iam::123456789012:role/Terraform", "arn:aws:iam::123456789012:user/jdoe"]
  }

  assert {
    condition     = length(aws_eks_access_entry.admin) == 2 && length(aws_eks_access_policy_association.admin) == 2
    error_message = "Each admin principal needs an access entry and a policy association."
  }
  assert {
    condition     = alltrue([for a in aws_eks_access_policy_association.admin : endswith(a.policy_arn, "/AmazonEKSClusterAdminPolicy")])
    error_message = "Admin principals should get the cluster admin policy."
  }
}

run "cluster_role_permissions" {
  command = plan

  assert {
    condition = toset([
      aws_iam_role_policy_attachment.cluster_policy.policy_arn,
      aws_iam_role_policy_attachment.cluster_compute_policy.policy_arn,
      aws_iam_role_policy_attachment.cluster_block_storage_policy.policy_arn,
      aws_iam_role_policy_attachment.cluster_load_balancing_policy.policy_arn,
      aws_iam_role_policy_attachment.cluster_networking_policy.policy_arn,
      ]) == toset([
      "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy",
      "arn:aws:iam::aws:policy/AmazonEKSComputePolicy",
      "arn:aws:iam::aws:policy/AmazonEKSBlockStoragePolicy",
      "arn:aws:iam::aws:policy/AmazonEKSLoadBalancingPolicy",
      "arn:aws:iam::aws:policy/AmazonEKSNetworkingPolicy",
    ])
    error_message = "Auto Mode needs all five managed cluster policies."
  }
  assert {
    condition = alltrue([for r in [
      aws_iam_role_policy_attachment.cluster_policy.role,
      aws_iam_role_policy_attachment.cluster_compute_policy.role,
      aws_iam_role_policy_attachment.cluster_block_storage_policy.role,
      aws_iam_role_policy_attachment.cluster_load_balancing_policy.role,
      aws_iam_role_policy_attachment.cluster_networking_policy.role,
    ] : r == "ops-cluster-role"])
    error_message = "Cluster policies should be attached to the cluster role."
  }
  assert {
    condition = (
      one(data.aws_iam_policy_document.cluster_role_trust_policy.statement).effect == "Allow" &&
      toset(one(data.aws_iam_policy_document.cluster_role_trust_policy.statement).actions) == toset(["sts:AssumeRole", "sts:TagSession"]) &&
      one(one(data.aws_iam_policy_document.cluster_role_trust_policy.statement).principals).identifiers == toset(["eks.amazonaws.com"])
    )
    error_message = "Only EKS may assume the cluster role, and it needs sts:TagSession for NodeClasses."
  }
}

run "node_role_permissions" {
  command = plan

  assert {
    condition = toset([
      aws_iam_role_policy_attachment.node_minimal_policy.policy_arn,
      aws_iam_role_policy_attachment.node_ecr_pull_policy.policy_arn,
      ]) == toset([
      "arn:aws:iam::aws:policy/AmazonEKSWorkerNodeMinimalPolicy",
      "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly",
    ])
    error_message = "Auto Mode nodes need the minimal worker policy and ECR pull access."
  }
  assert {
    condition = (
      aws_iam_role_policy_attachment.node_minimal_policy.role == "ops-auto-node-role" &&
      aws_iam_role_policy_attachment.node_ecr_pull_policy.role == "ops-auto-node-role"
    )
    error_message = "Node policies should be attached to the node role."
  }
  assert {
    condition = (
      toset(one(data.aws_iam_policy_document.node_assume_role.statement).actions) == toset(["sts:AssumeRole"]) &&
      one(one(data.aws_iam_policy_document.node_assume_role.statement).principals).identifiers == toset(["ec2.amazonaws.com"])
    )
    error_message = "Only EC2 may assume the node role."
  }
}
