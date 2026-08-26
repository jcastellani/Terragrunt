locals {
  aws_region_name = "us-east-2"
  tags = {
    Region = local.aws_region_name
  }
}
