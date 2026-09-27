# AWS Transit Gateway
An AWS Transit Gateway (TGW) is a regional resource provided by AWS to act as a central router for multiple VPCs, VPN
endpoints and other AWS services in the same region.  TGWs belong to AWS, so they don't live in any client network,
but they can connect to client VPCs, including their private subnets.  TGWs can be configured across accounts, but we 
don't handle that case here yet.

In general, TGWs work at network level 3, so they are basically just packet routers.  One of the primary benefits of
using a TGW is that it minimizes routing toil when multiple VPCs need to communicate with each other or other supported
services.  TGW routing tables can be propagated to their attached VPCs, making inter-VPC routing fairly easy vs. 
maintaining all of those endpoints and routes by hand or in IaC.

TGWs were recently enhanced to allow for direct connections to AWS Client VPN endpoints, eliminating the need for a
dedicated VPC for VPN traffic (yes!).  We currently connect all of our VPCs to the TGW as well as our single Client VPN 
endpoint.

There is one gotcha when using a TGW in this way.  The CIDR assigned to the TGW cannot overlap the CIDRs of its 
attachments, so here it cannot overlap any of our VPC CIDRs and it cannot overlap the address pool used for client VPN
connections.  We try to keep this simple by keeping our VPC CIDRs in the 10.0.0.0/8 range and our VPN in a 17.20.0.0
range.

AWS documentation: https://docs.aws.amazon.com/pdfs/reference-architecture-diagrams/latest/centralizing-vpc-endpoints-tgw/centralizing-vpc-endpoints-tgw.pdf
