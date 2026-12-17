resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  # AWS validates GitHub's OIDC certificate against its own trusted CA library,
  # so a thumbprint is no longer required (optional since AWS provider 5.x).
}
