# Plan-only, mocked-provider tests.
#
#   cd modules/aws/helm && tofu init -backend=false && tofu test

mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock"
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{}"
    }
  }
}
mock_provider "helm" {}

variables {
  chart_name             = "atlantis"
  chart_repository       = "https://runatlantis.github.io/helm-charts"
  cluster_name           = "ops"
  namespace              = "atlantis"
  pod_identity_role_name = "atlantis"
  release_name           = "atlantis"
  service_account_name   = "atlantis"
}

run "release_with_pod_identity" {
  command = plan

  variables {
    pod_identity_policies = [
      { effect = "Allow", actions = ["s3:GetObject"], resources = ["*"] },
    ]
  }

  assert {
    condition     = length(aws_iam_role.pod_role) == 1 && length(aws_eks_pod_identity_association.this) == 1
    error_message = "Pod identity role and association should be created by default."
  }
  assert {
    condition     = aws_eks_pod_identity_association.this[0].service_account == "atlantis" && aws_eks_pod_identity_association.this[0].namespace == "atlantis"
    error_message = "Association should bind the release's service account in its namespace."
  }
  assert {
    condition     = helm_release.this.create_namespace
    error_message = "A non-default namespace should be created."
  }
}

run "without_pod_identity_in_default_namespace" {
  command = plan

  variables {
    create_pod_identity_association = false
    namespace                       = "default"
  }

  assert {
    condition     = length(aws_iam_role.pod_role) == 0 && length(aws_iam_role_policy.pod_role_policy) == 0 && length(aws_eks_pod_identity_association.this) == 0
    error_message = "No IAM resources when create_pod_identity_association = false."
  }
  assert {
    condition     = !helm_release.this.create_namespace
    error_message = "The default namespace must not be created."
  }
}

run "pod_policy_statements" {
  command = plan

  variables {
    pod_identity_policies = [
      { effect = "Allow", actions = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"], resources = ["arn:aws:secretsmanager:us-east-2:123456789012:secret:dev/*"] },
      { effect = "Deny", actions = ["secretsmanager:DeleteSecret"], resources = ["*"] },
    ]
  }

  assert {
    condition     = length(data.aws_iam_policy_document.pod_policy[0].statement) == 2
    error_message = "One policy statement per pod_identity_policies entry."
  }
  assert {
    condition = (
      data.aws_iam_policy_document.pod_policy[0].statement[0].effect == "Allow" &&
      data.aws_iam_policy_document.pod_policy[0].statement[0].actions == toset(["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]) &&
      data.aws_iam_policy_document.pod_policy[0].statement[0].resources == toset(["arn:aws:secretsmanager:us-east-2:123456789012:secret:dev/*"])
    )
    error_message = "Statement effect, actions and resources should come from pod_identity_policies, in order."
  }
  assert {
    condition     = data.aws_iam_policy_document.pod_policy[0].statement[1].effect == "Deny"
    error_message = "Deny statements should be kept."
  }
  assert {
    condition     = aws_iam_role_policy.pod_role_policy[0].role == aws_iam_role.pod_role[0].name
    error_message = "The pod policy should be attached to the pod role."
  }
  assert {
    condition = (
      toset(one(data.aws_iam_policy_document.assume_pod_role[0].statement).actions) == toset(["sts:AssumeRole", "sts:TagSession"]) &&
      one(one(data.aws_iam_policy_document.assume_pod_role[0].statement).principals).identifiers == toset(["pods.eks.amazonaws.com"])
    )
    error_message = "Only EKS Pod Identity may assume the pod role, and it needs sts:TagSession."
  }
}
