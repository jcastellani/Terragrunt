<h1>ExternalDNS module</h1>

Deploys [ExternalDNS](https://github.com/kubernetes-sigs/external-dns) to an EKS cluster via the
upstream Helm chart, with AWS credentials supplied through **EKS Pod Identity** (no OIDC/IRSA
provider required).

What it creates:

- IAM role + Route53 policy, trusted by `pods.eks.amazonaws.com`
- `aws_eks_pod_identity_association` binding the role to `namespace` / `service_account_name`
- `helm_release.external_dns`
- optionally the `eks-pod-identity-agent` addon (leave off for EKS Auto Mode)

The caller must configure the `helm` provider against the target cluster. See the Terragrunt unit
at `../../../config/dev/aws/us-east-2/eks/clusters/ops.bak/external-dns/` for the generated provider block.
