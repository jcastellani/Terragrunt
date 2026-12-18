# Plan-only tests: every provider is mocked, so these need no AWS credentials and create nothing.
#
#   cd modules/aws/vpc && tofu init -backend=false && tofu test

mock_provider "aws" {
  override_data {
    target = data.aws_availability_zones.azs
    values = {
      # Deliberately more AZs than az_count, to check only the first ones are used.
      names = ["us-east-2a", "us-east-2b", "us-east-2c", "us-east-2d"]
    }
  }
  override_data {
    target = data.aws_region.this
    values = {
      region = "us-east-2"
    }
  }
}

# The upstream VPC module is tested upstream; stub its outputs so we test only our wiring.
override_module {
  target = module.vpc
  outputs = {
    vpc_id                  = "vpc-123"
    name                    = "test"
    private_subnets         = ["subnet-priv-a", "subnet-priv-b", "subnet-priv-c"]
    public_subnets          = ["subnet-pub-a", "subnet-pub-b", "subnet-pub-c"]
    private_route_table_ids = ["rtb-priv-a", "rtb-priv-b", "rtb-priv-c"]
    public_route_table_ids  = ["rtb-pub"]
  }
}

variables {
  cidr                      = "10.1.0.0/16"
  default_route53_zone_name = "dev.example.com"
  eks_private_subnet_tags   = {}
  eks_public_subnet_tags    = {}
  internal_cidrs            = ["10.0.0.0/8"]
  name                      = "test"
  tags                      = { Env = "test" }
}

# --- Subnet layout ---

run "default_subnet_layout" {
  command = plan

  assert {
    condition     = jsonencode(local.azs) == jsonencode(["us-east-2a", "us-east-2b", "us-east-2c"])
    error_message = "Should use the first az_count (3) AZs, in order."
  }
  assert {
    condition     = jsonencode(local.public_subnets) == jsonencode(["10.1.0.0/24", "10.1.1.0/24", "10.1.2.0/24"])
    error_message = "Public subnets should be /24s at netnums 0..az_count-1."
  }
  assert {
    condition     = jsonencode(local.private_subnets) == jsonencode(["10.1.3.0/24", "10.1.4.0/24", "10.1.5.0/24"])
    error_message = "Private subnets should be /24s starting at private_subnet_netnum_offset."
  }
}

run "custom_az_count_and_offset" {
  command = plan

  variables {
    az_count                     = 2
    private_subnet_netnum_offset = 10
  }

  assert {
    condition     = jsonencode(local.azs) == jsonencode(["us-east-2a", "us-east-2b"])
    error_message = "az_count = 2 should use the first two AZs."
  }
  assert {
    condition     = jsonencode(local.public_subnets) == jsonencode(["10.1.0.0/24", "10.1.1.0/24"])
    error_message = "Public subnets are wrong for az_count = 2."
  }
  assert {
    condition     = jsonencode(local.private_subnets) == jsonencode(["10.1.10.0/24", "10.1.11.0/24"])
    error_message = "Private subnets should start at netnum 10."
  }
}

run "subnets_never_overlap" {
  command = plan

  variables {
    az_count                     = 4
    private_subnet_netnum_offset = 4
  }

  assert {
    condition     = length(distinct(concat(local.public_subnets, local.private_subnets))) == 8
    error_message = "Public and private subnets overlap."
  }
}

# --- Variable validation ---

run "az_count_below_two_is_rejected" {
  command = plan

  variables {
    az_count                     = 1
    private_subnet_netnum_offset = 3
  }

  expect_failures = [var.az_count]
}

run "private_offset_overlapping_public_is_rejected" {
  command = plan

  variables {
    az_count                     = 3
    private_subnet_netnum_offset = 2
  }

  expect_failures = [var.private_subnet_netnum_offset]
}

# --- Endpoints and security groups ---

run "default_vpc_endpoints" {
  command = plan

  assert {
    condition     = toset(keys(aws_vpc_endpoint.interface)) == toset(["ecr.dkr", "ecr.api", "eks", "sts"])
    error_message = "Unexpected default interface endpoints."
  }
  assert {
    condition     = aws_vpc_endpoint.interface["sts"].service_name == "com.amazonaws.us-east-2.sts"
    error_message = "Interface endpoint service name should include the region."
  }
  assert {
    condition     = aws_vpc_endpoint.interface["sts"].private_dns_enabled
    error_message = "Interface endpoints need private DNS."
  }
  assert {
    condition     = aws_vpc_endpoint.gateway["s3"].service_name == "com.amazonaws.us-east-2.s3"
    error_message = "Gateway endpoint service name should include the region."
  }
  assert {
    condition     = toset(aws_vpc_endpoint.gateway["s3"].route_table_ids) == toset(["rtb-priv-a", "rtb-priv-b", "rtb-priv-c", "rtb-pub"])
    error_message = "Gateway endpoints should attach to every private and public route table."
  }
}

run "security_groups_allow_internal_cidrs" {
  command = plan

  variables {
    internal_cidrs = ["10.0.0.0/8", "172.16.0.0/22"]
  }

  assert {
    condition     = toset([for r in aws_security_group.allow_internal_http.ingress : r.from_port]) == toset([80, 443, 8080])
    error_message = "allow_internal_http should open 80, 443 and 8080."
  }
  assert {
    condition = alltrue([
      for sg in [aws_security_group.allow_internal_http, aws_security_group.allow_ping_internal, aws_security_group.allow_ssh_internal] :
      alltrue([for r in sg.ingress : toset(r.cidr_blocks) == toset(["10.0.0.0/8", "172.16.0.0/22"])])
    ])
    error_message = "Every internal security group rule should allow exactly internal_cidrs."
  }
}

# --- Route 53 ---

run "primary_vpc_creates_default_zone" {
  command = plan

  variables {
    is_primary_vpc_for_env        = true
    associated_route53_zone_names = ["dev.example.com", "other.example.com"]
  }

  assert {
    condition     = length(aws_route53_zone.default) == 1
    error_message = "The primary VPC should create the default private zone."
  }
  assert {
    condition     = local.associated_zones == toset(["other.example.com"])
    error_message = "The primary VPC shouldn't also associate with the default zone it created inline."
  }
}

run "non_primary_vpc_associates_with_default_zone" {
  command = plan

  variables {
    is_primary_vpc_for_env        = false
    associated_route53_zone_names = ["dev.example.com"]
  }

  assert {
    condition     = length(aws_route53_zone.default) == 0
    error_message = "Only the primary VPC should create the default zone."
  }
  assert {
    condition     = jsonencode(keys(aws_route53_zone_association.this)) == jsonencode(["dev.example.com"])
    error_message = "A non-primary VPC should associate with the default zone."
  }
}

run "primary_vpc_without_zones_creates_nothing" {
  command = plan

  variables {
    is_primary_vpc_for_env = true
  }

  assert {
    condition     = length(aws_route53_zone.default) == 0 && length(aws_route53_zone_association.this) == 0
    error_message = "No zone names = no zone and no associations."
  }
}

# --- Route 53 Resolver inbound endpoint ---

run "inbound_resolver_disabled_by_default" {
  command = plan

  assert {
    condition     = length(aws_route53_resolver_endpoint.inbound) == 0 && length(aws_security_group.inbound_resolver) == 0
    error_message = "The resolver endpoint should only be created when inbound_resolver_allowed_cidrs is set."
  }
  assert {
    condition     = output.inbound_resolver_ips == []
    error_message = "inbound_resolver_ips should be [] when the endpoint is disabled."
  }
}

run "inbound_resolver_enabled" {
  command = plan

  variables {
    inbound_resolver_allowed_cidrs = ["172.16.0.0/22"]
  }

  assert {
    condition     = length(aws_route53_resolver_endpoint.inbound) == 1
    error_message = "The resolver endpoint should be created."
  }
  assert {
    condition     = toset([for a in aws_route53_resolver_endpoint.inbound[0].ip_address : a.subnet_id]) == toset(["subnet-priv-a", "subnet-priv-b"])
    error_message = "The resolver should use the first two private subnets."
  }
  assert {
    condition = alltrue([
      for r in aws_security_group.inbound_resolver[0].ingress : r.from_port == 53 && jsonencode(r.cidr_blocks) == jsonencode(["172.16.0.0/22"])
    ])
    error_message = "The resolver SG should only allow DNS from inbound_resolver_allowed_cidrs."
  }
  assert {
    condition     = toset([for r in aws_security_group.inbound_resolver[0].ingress : r.protocol]) == toset(["tcp", "udp"])
    error_message = "The resolver SG should allow DNS over both TCP and UDP."
  }
}

# --- Transit Gateway ---

run "no_tgw_attachment_by_default" {
  command = plan

  assert {
    condition     = length(aws_ec2_transit_gateway_vpc_attachment.this) == 0 && length(aws_route.tgw) == 0
    error_message = "Without tgw_id there should be no attachment and no TGW routes."
  }
}

run "tgw_attachment_and_routes" {
  command = plan

  variables {
    tgw_id                       = "tgw-123"
    transit_gateway_routed_cidrs = ["10.0.0.0/8", "172.16.0.0/22"]
  }

  assert {
    condition     = length(aws_ec2_transit_gateway_vpc_attachment.this) == 1
    error_message = "tgw_id set should create the attachment."
  }
  assert {
    condition     = aws_ec2_transit_gateway_vpc_attachment.this[0].subnet_ids == toset(["subnet-priv-a", "subnet-priv-b", "subnet-priv-c"])
    error_message = "The attachment should use the private subnets."
  }
  assert {
    # 4 route tables x 2 CIDRs
    condition     = length(aws_route.tgw) == 8
    error_message = "Expected one TGW route per (route table, routed CIDR) pair."
  }
  assert {
    condition     = aws_route.tgw["public-0|172.16.0.0/22"].route_table_id == "rtb-pub"
    error_message = "Route keys should map to the right route table."
  }
  assert {
    condition     = alltrue([for r in aws_route.tgw : r.transit_gateway_id == "tgw-123"])
    error_message = "Every TGW route should target tgw_id."
  }
}

run "outputs" {
  command = plan

  assert {
    condition     = output.id == "vpc-123" && output.name == "test"
    error_message = "id/name outputs should come from the VPC module."
  }
  assert {
    condition     = jsonencode(output.private_subnet_ids) == jsonencode(["subnet-priv-a", "subnet-priv-b", "subnet-priv-c"])
    error_message = "private_subnet_ids should come from the VPC module."
  }
}
