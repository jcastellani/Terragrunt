# Plan-only, mocked-provider tests.
#
#   cd modules/aws/tgw && tofu init -backend=false && tofu test

mock_provider "aws" {}

override_module {
  target = module.tgw
  outputs = {
    ec2_transit_gateway_arn                                = "arn:aws:ec2:us-east-2:123456789012:transit-gateway/tgw-mock"
    ec2_transit_gateway_id                                 = "tgw-mock"
    ec2_transit_gateway_owner_id                           = "123456789012"
    ec2_transit_gateway_association_default_route_table_id = "tgw-rtb-mock"
    ec2_transit_gateway_propagation_default_route_table_id = "tgw-rtb-mock"
  }
}

variables {
  name                        = "core"
  description                 = "Core transit gateway"
  amazon_side_asn             = 64512
  tags                        = { Env = "dev" }
  transit_gateway_cidr_blocks = ["10.255.0.0/24"]
}

run "outputs" {
  command = plan

  assert {
    condition     = output.id == "tgw-mock" && output.arn == "arn:aws:ec2:us-east-2:123456789012:transit-gateway/tgw-mock"
    error_message = "id and arn should come from the transit gateway."
  }
  assert {
    condition     = output.owner_account_id == "123456789012"
    error_message = "owner_account_id should come from the transit gateway."
  }
  assert {
    condition     = output.association_default_route_table_id == output.propagation_default_route_table_id
    error_message = "Default association and propagation are both on, so they should share one route table."
  }
  assert {
    condition     = output.name == "core" && output.amazon_side_asn == 64512 && output.cidr_blocks == tolist(["10.255.0.0/24"])
    error_message = "name, ASN and CIDR blocks should pass through."
  }
}
