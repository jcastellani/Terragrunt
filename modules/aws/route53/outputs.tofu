output "public_zone_ids" {
  value = { for name, z in aws_route53_zone.public : name => z.zone_id }
}

output "private_zone_ids" {
  value = { for name, z in aws_route53_zone.private : name => z.zone_id }
}
