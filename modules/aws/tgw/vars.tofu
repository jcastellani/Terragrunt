variable "amazon_side_asn" {
  type    = number
  default = "65002"
}

variable "deployment_environment" {
  type = string
}

variable "description" {
  type = string
}

variable "region" {
  type = string
}

variable "tags" {
  type = map(string)
}
