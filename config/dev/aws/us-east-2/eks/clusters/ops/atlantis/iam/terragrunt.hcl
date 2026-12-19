locals {
  access_key_id_ssm_name = "/dev/iam/access_key/atlantis"
  create_api_key = true
  enable_console_access = false
  secret_access_key_ssm_name = "/dev/iam/access_key/atlantis/secret"
  username = "atlantis"
}

terraform {
  source = "../../../../../../../../../modules/aws/iam/user"
}

inputs = {
  access_key_id_ssm_name = local.access_key_id_ssm_name
  create_api_key = local.create_api_key
  enable_console_access = local.enable_console_access
  secret_access_key_ssm_name = local.secret_access_key_ssm_name
  username = local.username
}
