# Plan-only, mocked-provider tests.
#
#   cd modules/aws/client-vpn && tofu init -backend=false && tofu test

mock_provider "aws" {
  mock_resource "aws_acm_certificate" {
    defaults = {
      arn = "arn:aws:acm:us-east-2:123456789012:certificate/mock-ca"
    }
  }
}
mock_provider "tls" {}

variables {
  client_cidr_block                  = "172.16.0.0/22"
  client_common_names                = ["alice", "bob"]
  endpoint_public_dns_name           = "vpn.example.com"
  endpoint_public_dns_zone           = "example.com"
  name                               = "dev-vpn"
  server_certificate_arn             = "arn:aws:acm:us-east-2:123456789012:certificate/server"
  transit_gateway_id                 = "tgw-123"
  transit_gateway_availability_zones = ["us-east-2a", "us-east-2b"]
}

run "defaults" {
  command = plan

  assert {
    condition     = aws_ec2_client_vpn_endpoint.this.transport_protocol == "udp" && aws_ec2_client_vpn_endpoint.this.split_tunnel
    error_message = "Should default to UDP with split tunnel."
  }
  assert {
    condition     = one(aws_ec2_client_vpn_endpoint.this.transit_gateway_configuration).transit_gateway_id == "tgw-123"
    error_message = "The endpoint should attach to the TGW."
  }
  assert {
    condition     = one(aws_ec2_client_vpn_endpoint.this.authentication_options).type == "certificate-authentication"
    error_message = "The endpoint should use mutual TLS."
  }
  assert {
    condition     = toset(keys(aws_ec2_client_vpn_authorization_rule.this)) == toset(["10.0.0.0/8"]) && toset(keys(aws_ec2_client_vpn_route.this)) == toset(["10.0.0.0/8"])
    error_message = "Default authorized_target_cidrs should get one auth rule and one route."
  }
  assert {
    condition     = aws_cloudwatch_log_group.this.name == "/aws/clientvpn/dev-vpn" && aws_cloudwatch_log_group.this.retention_in_days == 90
    error_message = "Log group name/retention is wrong."
  }
  assert {
    condition     = aws_route53_record.cname.name == "vpn.example.com" && aws_route53_record.cname.type == "CNAME"
    error_message = "Should publish a CNAME for the endpoint."
  }
  assert {
    condition     = aws_acm_certificate.ca.tags["Name"] == "dev-vpn-ca"
    error_message = "CA cert should be tagged <name>-ca."
  }
}

run "one_cert_per_client" {
  command = plan

  assert {
    condition     = toset(keys(tls_locally_signed_cert.client)) == toset(["alice", "bob"])
    error_message = "One client cert per client_common_names entry."
  }
  assert {
    condition     = one(tls_cert_request.client["alice"].subject).common_name == "alice"
    error_message = "Client cert CN should be the client name."
  }
  assert {
    condition     = contains(tls_locally_signed_cert.client["bob"].allowed_uses, "client_auth")
    error_message = "Client certs must allow client_auth."
  }
  assert {
    condition     = tls_self_signed_cert.ca.is_ca_certificate && one(tls_self_signed_cert.ca.subject).common_name == "dev-vpn CA"
    error_message = "CA cert should be a CA named '<name> CA'."
  }
}

run "multiple_target_cidrs" {
  command = plan

  variables {
    authorized_target_cidrs = ["10.0.0.0/8", "192.168.0.0/16"]
  }

  assert {
    condition     = length(aws_ec2_client_vpn_authorization_rule.this) == 2 && length(aws_ec2_client_vpn_route.this) == 2
    error_message = "Every target CIDR needs an auth rule and a route."
  }
  assert {
    condition     = aws_ec2_client_vpn_route.this["192.168.0.0/16"].destination_cidr_block == "192.168.0.0/16"
    error_message = "Route destination should match its CIDR."
  }
}

run "invalid_transport_protocol_is_rejected" {
  command = plan

  variables {
    transport_protocol = "icmp"
  }

  expect_failures = [var.transport_protocol]
}

# The mocked tls provider gives every instance the same fake PEM, so this can't tell alice's key
# from bob's -- it checks each entry is built from the client cert/key and the CA.
run "client_configs_output" {
  command = plan

  assert {
    condition     = nonsensitive(toset(keys(output.client_configs))) == toset(["alice", "bob"])
    error_message = "One client config per client_common_names entry."
  }
  assert {
    condition = nonsensitive(alltrue([for name in ["alice", "bob"] :
      output.client_configs[name].certificate_pem == tls_locally_signed_cert.client[name].cert_pem &&
      output.client_configs[name].private_key_pem == tls_private_key.client[name].private_key_pem &&
      output.client_configs[name].ca_certificate_pem == tls_self_signed_cert.ca.cert_pem
    ]))
    error_message = "Each client config should hold that client's own cert and key, plus the client CA."
  }
  assert {
    condition     = tls_private_key.client["alice"].algorithm == tls_private_key.ca.algorithm
    error_message = "Client and CA keys should use the same algorithm."
  }
}
