output "id" {
  description = "ID of the VPC."
  value       = module.vpc.vpc_id
}

output "inbound_resolver_ips" {
  description = "IPs of the Route 53 Resolver inbound endpoint, or [] if it isn't enabled."
  value       = local.inbound_resolver_enabled ? sort([for a in aws_route53_resolver_endpoint.inbound[0].ip_address : a.ip]) : []
}

output "name" {
  description = "Name of the VPC."
  value       = module.vpc.name
}

output "private_subnet_ids" {
  description = "IDs of the private subnets, one per AZ, in AZ order."
  value       = module.vpc.private_subnets
}

output "public_subnet_ids" {
  description = "IDs of the public subnets, one per AZ, in AZ order."
  value       = module.vpc.public_subnets
}
