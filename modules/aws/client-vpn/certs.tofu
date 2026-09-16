# Self-signed CA, imported into ACM as root_certificate_chain_arn for mutual-TLS client
# authentication. The endpoint's own server_certificate_arn is a separate, publicly-trusted
# cert wired in from modules/aws/acm -- clients only need to trust this CA to validate each
# other's client certs, not to validate the server.
resource "tls_private_key" "ca" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "ca" {
  private_key_pem = tls_private_key.ca.private_key_pem

  subject {
    common_name  = "${var.name} CA"
    organization = var.certificate_organization
  }

  validity_period_hours = var.ca_validity_hours
  is_ca_certificate     = true

  allowed_uses = [
    "cert_signing",
    "crl_signing",
    "digital_signature",
    "key_encipherment",
  ]
}

resource "aws_acm_certificate" "ca" {
  private_key      = tls_private_key.ca.private_key_pem
  certificate_body = tls_self_signed_cert.ca.cert_pem

  tags = merge(var.tags, { Name = "${var.name}-ca" })

  lifecycle {
    create_before_destroy = true
  }
}

# One client cert per client_common_names entry, signed by the CA above. Not uploaded
# anywhere -- see the client_configs output for out-of-band distribution.
resource "tls_private_key" "client" {
  for_each = toset(var.client_common_names)

  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_cert_request" "client" {
  for_each = toset(var.client_common_names)

  private_key_pem = tls_private_key.client[each.key].private_key_pem

  subject {
    common_name  = each.key
    organization = var.certificate_organization
  }
}

resource "tls_locally_signed_cert" "client" {
  for_each = toset(var.client_common_names)

  cert_request_pem  = tls_cert_request.client[each.key].cert_request_pem
  ca_private_key_pem = tls_private_key.ca.private_key_pem
  ca_cert_pem        = tls_self_signed_cert.ca.cert_pem

  validity_period_hours = var.client_validity_hours

  allowed_uses = [
    "digital_signature",
    "key_encipherment",
    "client_auth",
  ]
}
