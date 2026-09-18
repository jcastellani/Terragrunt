# 1. Standard trust policy explicitly for EKS Pod Identity
data "aws_iam_policy_document" "pod_identity_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

# 2. Minimal permissions policy required by ExternalDNS for Route53
data "aws_iam_policy_document" "route53_permissions" {
  statement {
    effect    = "Allow"
    actions   = ["route53:ChangeResourceRecordSets"]
    resources = ["arn:aws:route53:::hostedzone/*"]
  }

  statement {
    effect = "Allow"
    actions = [
      "route53:ListHostedZones",
      "route53:ListResourceRecordSets",
      "route53:ListTagsForResource"
    ]
    resources = ["*"]
  }
}

# 3. Create the IAM Role
resource "aws_iam_role" "external_dns" {
  name               = "eks-external-dns-pod-identity-role"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
}

# 4. Attach the permissions policy to the IAM Role
resource "aws_iam_role_policy" "external_dns" {
  name   = "external-dns-route53-policy"
  role   = aws_iam_role.external_dns.id
  policy = data.aws_iam_policy_document.route53_permissions.json
}
