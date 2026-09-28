# AWS Client VPN

Creates an [AWS Client VPN](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/what-is.html)
endpoint authenticated with mutual TLS -- no Active Directory / SSO dependency. It:

- Generates a self-signed CA and imports it into ACM as the client-authentication root
  (`certs.tofu`); the endpoint uses it to validate client certs. The endpoint's server
  certificate is a separate, publicly-trusted cert (`server_certificate_arn`, from
  `modules/aws/acm`), which clients validate against the public CAs in their `.ovpn` `<ca>`
  block -- clients never need to trust the self-signed CA.
- Generates one client certificate per `client_common_names` entry, signed by the same CA, but
  does **not** upload them anywhere -- distribute the `client_configs` output (sensitive) out of
  band.
- Creates the endpoint attached directly to a Transit Gateway (`transit_gateway_id`), authorizes
  routes `authorized_target_cidrs` into the TGW, logs connections to CloudWatch, and CNAMEs
  `endpoint_public_dns_name` to the endpoint.

## Building a client's `.ovpn` profile

1. `aws ec2 export-client-vpn-client-configuration --client-vpn-endpoint-id <id>` for the base
   config (server, port, `<ca>` block already filled in). Keep that `<ca>` block -- don't replace
   it with `ca_certificate_pem`, which is the client CA.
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
  Transit Gateway (see `modules/aws/tgw`). In TGW mode AWS adds no routes automatically, so every
  range clients need (including the DNS servers' when `split_tunnel = true`) must be listed.
- Client source IPs aren't NATed in TGW mode: destination security groups must allow
  `client_cidr_block`.
- `dns_servers` can't be a VPC's Amazon-provided resolver (VPC CIDR + 2) -- it isn't reachable
  through the TGW. Use Route 53 Resolver inbound endpoint IPs (see `modules/aws/vpc`,
  `inbound_resolver_allowed_cidrs`).
- `split_tunnel = true` (default) only routes `authorized_target_cidrs` over the VPN. Setting it
  `false` routes all client traffic through the VPN, which requires a `0.0.0.0/0` route in the
  TGW route table to a VPC with internet egress (NAT/IGW) -- this module doesn't set that up.
- Certificates are self-signed with no revocation mechanism (no CRL). To cut off a client, remove
  its `client_common_names` entry and rotate the CA if you suspect the key leaked, or move to
  AWS-managed certificate authentication instead.
- This module was originally created by Claude Code but has been reviewed and updated for correctness and clarity 
