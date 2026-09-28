# Per-client cert/key for building a .ovpn profile. Combine with the AWS-exported base config
# (see README): this supplies the <cert>/<key> blocks. Keep the exported <ca> block as-is --
# it holds the public CAs that validate the server cert. ca_certificate_pem is the client CA,
# included for reference only; don't put it in <ca>.
output "client_configs" {
  description = "Per-client-name map of {ca_certificate_pem, certificate_pem, private_key_pem}."
  sensitive   = true
  value = {
    for name in var.client_common_names : name => {
      ca_certificate_pem = tls_self_signed_cert.ca.cert_pem
      certificate_pem    = tls_locally_signed_cert.client[name].cert_pem
      private_key_pem    = tls_private_key.client[name].private_key_pem
    }
  }
}

output "client_vpn_endpoint_dns_name" {
  value = aws_ec2_client_vpn_endpoint.this.dns_name
}

output "client_vpn_endpoint_id" {
  value = aws_ec2_client_vpn_endpoint.this.id
}
