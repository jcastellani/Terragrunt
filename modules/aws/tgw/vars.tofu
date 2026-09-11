variable "amazon_side_asn" {
  type    = number
  default = 65002
}

variable "description" {
  type = string
}

variable "name" {
  type = string
}

variable "tags" {
  type = map(string)
}
