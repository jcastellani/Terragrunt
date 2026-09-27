output "amazon_side_asn" {
  description = "BGP ASN on the AWS side of the transit gateway, for Site-to-Site VPN or Direct Connect peers."
  value       = var.amazon_side_asn
}

# Default route table association and propagation are both enabled, so these are the same route
# table: every attachment is associated with it and propagates its routes into it. Use it to add
# static routes (e.g. a blackhole, or a route to an attachment that doesn't propagate).
output "association_default_route_table_id" {
  description = "ID of the route table attachments are associated with by default."
  value       = module.tgw.ec2_transit_gateway_association_default_route_table_id
}

output "arn" {
  description = "ARN of the transit gateway."
  value       = module.tgw.ec2_transit_gateway_arn
}

output "cidr_blocks" {
  description = "Transit gateway CIDR blocks (where AWS places ENIs for attachments such as a Client VPN endpoint)."
  value       = var.transit_gateway_cidr_blocks
}

output "id" {
  description = "ID of the transit gateway, for VPC attachments and routes that target it."
  value       = module.tgw.ec2_transit_gateway_id
}

output "name" {
  description = "Name of the transit gateway."
  value       = var.name
}

output "owner_account_id" {
  description = "ID of the AWS account that owns the transit gateway."
  value       = module.tgw.ec2_transit_gateway_owner_id
}

output "propagation_default_route_table_id" {
  description = "ID of the route table attachments propagate their routes into by default."
  value       = module.tgw.ec2_transit_gateway_propagation_default_route_table_id
}
