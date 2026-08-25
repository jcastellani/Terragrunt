variable "username" {
  type = string
}

variable "create_api_key" {
  type    = bool
  default = false
}

variable "enable_console_access" {
  type    = bool
  default = false
}

variable "save_api_keys_to_ssm" {
  type    = bool
  default = false
}

variable "access_key_id_ssm_name" {
  type    = string
  default = null
}

variable "secret_access_key_ssm_name" {
  type    = string
  default = null
}

variable "groups" {
  type    = set(string)
  default = []
}
