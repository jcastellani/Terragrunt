# Plan-only, mocked-provider tests.
#
#   cd modules/aws/route53 && tofu init -backend=false && tofu test

mock_provider "aws" {}

run "public_zones_and_records" {
  command = plan

  variables {
    private_zones = []
    public_zones = [
      {
        name = "example.com"
        tags = { Team = "ops" }
        records = [
          { name = "example.com", type = "MX", values = ["10 mx1.example.net", "20 mx2.example.net"] },
          { name = "example.com", type = "TXT", ttl = 60, values = ["v=spf1 ~all"] },
        ]
      },
      {
        name    = "example.org"
        records = [{ name = "www.example.org", type = "A", values = ["192.0.2.1"] }]
      },
    ]
  }

  assert {
    condition     = toset(keys(aws_route53_zone.public)) == toset(["example.com", "example.org"])
    error_message = "One public zone per entry, keyed by name."
  }
  assert {
    condition     = aws_route53_zone.public["example.com"].tags == tomap({ Team = "ops" })
    error_message = "Zone tags should pass through."
  }
  assert {
    condition = toset(keys(aws_route53_record.public_records)) == toset([
      "example.com-example.com-MX",
      "example.com-example.com-TXT",
      "example.org-www.example.org-A",
    ])
    error_message = "Records should be keyed <zone>-<name>-<type>, so same-name records of different types don't collide."
  }
  assert {
    condition     = aws_route53_record.public_records["example.com-example.com-MX"].ttl == 300
    error_message = "ttl should default to 300."
  }
  assert {
    condition     = aws_route53_record.public_records["example.com-example.com-TXT"].ttl == 60
    error_message = "ttl should be overridable."
  }
  assert {
    condition     = length(aws_route53_zone.private) == 0
    error_message = "No private zones requested."
  }
}

run "private_zone_attached_to_vpcs" {
  command = plan

  variables {
    public_zones = []
    private_zones = [
      {
        name            = "internal.example.com"
        associated_vpcs = ["vpc-111", "vpc-222"]
        records         = []
      },
    ]
  }

  assert {
    condition     = toset([for v in aws_route53_zone.private["internal.example.com"].vpc : v.vpc_id]) == toset(["vpc-111", "vpc-222"])
    error_message = "The private zone should be created attached to every associated VPC."
  }
}

run "zone_id_outputs" {
  command = plan

  override_resource {
    target = aws_route53_zone.public
    values = { zone_id = "ZPUBLIC" }
  }
  override_resource {
    target = aws_route53_zone.private
    values = { zone_id = "ZPRIVATE" }
  }

  variables {
    public_zones = [{ name = "example.com", records = [] }]
    private_zones = [
      { name = "internal.example.com", associated_vpcs = ["vpc-111"], records = [] },
    ]
  }

  assert {
    condition     = tomap(output.public_zone_ids) == tomap({ "example.com" = "ZPUBLIC" })
    error_message = "public_zone_ids should map each public zone name to its ID."
  }
  assert {
    condition     = tomap(output.private_zone_ids) == tomap({ "internal.example.com" = "ZPRIVATE" })
    error_message = "private_zone_ids should map each private zone name to its ID."
  }
}
