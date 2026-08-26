# AWS Transit Gateway
An AWS Transit Gateway (TGW) is a regional resource provided by AWS to act as a central router for multiple VPCs in
the same region.  TGWs belong to AWS, in that they don't live in any client network, but can connect to client
VPCs, including their private subnets. TGWs CAN be configured across accounts and regions, but we don't handle that case
here (yet).

This module is basically a thin wrapper around the official TGW terraform module (`aws_ec2_transit_gateway`)

We define a single TGW with this module, additional configuration (e.g. attaching VPCs to this TGW) happens at the VPC
level.
###
