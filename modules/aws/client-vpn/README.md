# AWS Client VPN

Creates an [AWS Client VPN](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/what-is.html)
endpoint authenticated with mutual TLS -- no Active Directory / SSO dependency. It:

- Generates a self-signed CA and imports it into ACM as the client-authentication root
  (`certs.tofu`). The endpoint's server certificate is a separate, publicly-trusted cert
  (`server_certificate_arn`, from `modules/aws/acm`) -- clients only need to trust this CA to
  validate each other's client certs, not to validate the server.
- Generates one client certificate per `client_common_names` entry, signed by the same CA, but
  does **not** upload them anywhere -- distribute the `client_configs` output (sensitive) out of
  band.
- Creates the endpoint, associates it with `subnet_ids`, authorizes + routes
  `authorized_target_cidrs`, and logs connections to CloudWatch.

## Building a client's `.ovpn` profile

1. `aws ec2 export-client-vpn-client-configuration --client-vpn-endpoint-id <id>` for the base
   config (server, port, `<ca>` block already filled in).
2. Append, from `client_configs[<name>]`:
   ```
   <cert>
   -----BEGIN CERTIFICATE-----
   ...certificate_pem...
   -----END CERTIFICATE-----
   </cert>
   <key>
   -----BEGIN PRIVATE KEY-----
   ...private_key_pem...
   -----END PRIVATE KEY-----
   </key>
   ```

## Notes

- `authorized_target_cidrs` defaults to `10.0.0.0/8` -- everything reachable through the
  Transit Gateway (see `modules/aws/tgw`), not just the associated VPC. AWS already adds a route
  for each associated subnet's own VPC CIDR automatically; you don't need to (and shouldn't) list
  it again here.
- `split_tunnel = true` (default) only routes `authorized_target_cidrs` over the VPN. Setting it
  `false` routes all client traffic through the VPN, which requires the associated subnets to have
  their own internet egress (NAT/IGW) -- this module doesn't set that up.
- Certificates are self-signed with no revocation mechanism (no CRL). To cut off a client, remove
  its `client_common_names` entry and rotate the CA if you suspect the key leaked, or move to
  AWS-managed certificate authentication instead.
