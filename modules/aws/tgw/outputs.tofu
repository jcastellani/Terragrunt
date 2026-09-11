output "arn" {
  value = module.tgw.ec2_transit_gateway_arn
}

output "id" {
  value = module.tgw.ec2_transit_gateway_id
}

output "owner_account_id" {
  value = module.tgw.ec2_transit_gateway_owner_id
}
