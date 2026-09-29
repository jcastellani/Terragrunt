# ------------------------------------------------------------------------------------------------
# AWS Client VPN endpoint, attached directly to a Transit Gateway (var.transit_gateway_id) rather
# than to a specific VPC. Traffic for anything reachable through that TGW -- every attached spoke
# VPC, not just one -- is available without a per-VPC subnet association. Authorizes + routes
# client traffic to var.authorized_target_cidrs, and logs connections to CloudWatch.
# ------------------------------------------------------------------------------------------------
data "aws_route53_zone" "public" {
  name         = var.endpoint_public_dns_zone
  private_zone = false
}

# authorize_all_groups: cert-based auth has no directory groups to scope this to, so every
# connected client is authorized for these CIDRs.
resource "aws_ec2_client_vpn_authorization_rule" "this" {
  for_each = toset(var.authorized_target_cidrs)

  client_vpn_endpoint_id = aws_ec2_client_vpn_endpoint.this.id
  target_network_cidr    = each.value
  authorize_all_groups   = true

  # AWS can take well past the provider's 10-minute default to authorize/revoke these on a
  # TGW-attached endpoint (26+ minutes has been seen); timing out leaves the rule tainted.
  timeouts {
    create = "45m"
    delete = "45m"
  }
}

resource "aws_ec2_client_vpn_endpoint" "this" {
  description           = "Client VPN for ${var.name}"
  authentication_options {
    type                      = "certificate-authentication"
    root_certificate_chain_arn = aws_acm_certificate.ca.arn
  }

  client_cidr_block     = var.client_cidr_block
    connection_log_options {
    enabled               = true
    cloudwatch_log_group  = aws_cloudwatch_log_group.this.name
    cloudwatch_log_stream = aws_cloudwatch_log_stream.this.name
  }

  dns_servers           = var.dns_servers
  server_certificate_arn = var.server_certificate_arn
  split_tunnel          = var.split_tunnel
  tags = merge(var.tags, { Name = var.name })
  transport_protocol    = var.transport_protocol

  transit_gateway_configuration {
    transit_gateway_id = var.transit_gateway_id
    availability_zones = var.transit_gateway_availability_zones
  }
}

# No target_vpc_subnet_id: the endpoint has no subnet association in TGW mode, so a route with
# no explicit target implicitly egresses via the transit_gateway_configuration attachment. The
# TGW's own route table then decides delivery to whichever spoke VPC actually owns the CIDR.
resource "aws_ec2_client_vpn_route" "this" {
  for_each = toset(var.authorized_target_cidrs)

  client_vpn_endpoint_id = aws_ec2_client_vpn_endpoint.this.id
  destination_cidr_block = each.value
  description            = "route to ${each.value}"

  # Same slow AWS-side propagation as the authorization rules above.
  timeouts {
    create = "45m"
    delete = "45m"
  }
}

resource "aws_cloudwatch_log_group" "this" {
  name              = "/aws/clientvpn/${var.name}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

resource "aws_cloudwatch_log_stream" "this" {
  name           = "connections"
  log_group_name = aws_cloudwatch_log_group.this.name
}

resource "aws_route53_record" "cname" {
  name    = var.endpoint_public_dns_name
  records = [aws_ec2_client_vpn_endpoint.this.dns_name]
  ttl     = 300
  type    = "CNAME"
  zone_id = data.aws_route53_zone.public.id
}
