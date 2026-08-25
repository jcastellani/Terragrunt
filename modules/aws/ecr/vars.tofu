variable "aws_ecr_module_version" {
  type = string
  default = ">= 3.2.0"
}

variable "aws_region_name" {
  type = string
  default = "us-east-2"
}

variable "encryption_type" {
  type = string
  default = "AES256"
}

variable "repositories" {
  type = set(string)
}

variable "scan_pushed_images" {
  type = bool
  default = true
}
