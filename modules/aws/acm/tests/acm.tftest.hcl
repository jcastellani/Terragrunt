# Plan-only, mocked-provider tests.
#
#   cd modules/aws/acm && tofu init -backend=false && tofu test

mock_provider "aws" {
  mock_data "aws_route53_zone" {
    defaults = {
      id = "Z123"
    }
  }
}

override_module {
  target = module.acm
  outputs = {
    acm_certificate_arn    = "arn:aws:acm:us-east-2:123456789012:certificate/mock"
    acm_certificate_status = "ISSUED"
  }
}

run "one_certificate_per_domain_with_zones_looked_up_once" {
  command = plan

  variables {
    certificates = [
      { domain_name = "example.com", subject_alternate_names = ["*.example.com"], zone_name = "example.com" },
      { domain_name = "vpn.example.com", subject_alternate_names = [], zone_name = "example.com" },
      { domain_name = "example.org", subject_alternate_names = [], zone_name = "example.org" },
    ]
  }

  assert {
    condition     = toset(keys(local.certificates)) == toset(["example.com", "vpn.example.com", "example.org"])
    error_message = "Certificates should be keyed by domain_name."
  }
  assert {
    condition     = toset(keys(data.aws_route53_zone.zones)) == toset(["example.com", "example.org"])
    error_message = "Each distinct zone should be looked up exactly once."
  }
  assert {
    condition     = toset(keys(output.certificate_arns)) == toset(["example.com", "vpn.example.com", "example.org"])
    error_message = "certificate_arns should be keyed by domain_name."
  }
}
