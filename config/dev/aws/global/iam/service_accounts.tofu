module "argocd" {
  source = "../../../../../../../../modules/aws/iam/user"
  username = "argocd"
  groups = ["admins"]
  enable_console_access = false
  create_api_key = true
  save_api_keys_to_ssm = true
  access_key_id_ssm_name = "/dev/iam/access_key/argocd"
  secret_access_key_ssm_name = "/dev/iam/access_key/argocd/secret"
}

module "atlantis" {
  source = "../../../../../../../../modules/aws/iam/user"
  username = "atlantis"
  enable_console_access = false
  create_api_key = true
  save_api_keys_to_ssm = true
  access_key_id_ssm_name = "/dev/iam/access_key/atlantis"
  secret_access_key_ssm_name = "/dev/iam/access_key/atlantis/secret"
}
