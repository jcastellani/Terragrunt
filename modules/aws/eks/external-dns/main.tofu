# Add EKS Pod Identity Association for Auto Mode clusters
#
# Unconditional: this binds the IAM role to the pod's service account and must always exist,
# Auto Mode or not. It isn't gated by create_pod_identity_agent_addon -- that variable controls
# whether the separate eks-pod-identity-agent *addon* gets installed (skip it on Auto Mode,
# which ships Pod Identity support built in), a resource this module doesn't create at all.
resource "aws_eks_pod_identity_association" "external_dns" {
  cluster_name    = var.cluster_name
  namespace       = var.namespace
  service_account = var.service_account_name
  role_arn        = aws_iam_role.external_dns.arn
}

# 2. Deploy ExternalDNS Helm Chart
resource "helm_release" "external_dns" {
  name             = "external-dns"
  repository       = "https://kubernetes-sigs.github.io/external-dns/"
  chart            = "external-dns"
  version          = var.chart_version
  namespace        = var.namespace
  create_namespace = true

  # With Pod Identity, we let Helm create the SA but DO NOT annotate an IRSA role. Helm provider
  # v3 uses the `set` attribute (a list of objects), not repeatable `set { }` blocks.
  set = concat(
    [
      { name = "serviceAccount.create", value = tostring(var.create_service_account) },
      { name = "serviceAccount.name", value = var.service_account_name },
      { name = "provider", value = "aws" },
    ],
    [for i, domain in var.domain_filters : { name = "domainFilters[${i}]", value = domain }]
  )
}
