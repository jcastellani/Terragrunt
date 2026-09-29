# AWS Transit Gateway
An AWS Transit Gateway (TGW) is a regional resource that acts as a central router for multiple VPCs, VPN endpoints and
other networks in the same region.  A TGW lives in your AWS account but isn't inside any VPC. TGWs can be configured
across accounts and regions, but we don't handle that case here yet.

FYI, TGWs were recently enhanced to allow for direct connections to AWS Client VPN endpoints, eliminating the need for a
dedicated VPC for VPN traffic (yes!).  We currently connect all of our VPCs to the TGW as well as our single Client VPN
endpoint.

## TGW Attributes
There are 3 essential attributes for TGWs:
### Attachments
At the moment, TGW supports attachments to VPCs, Site-to-Site VPN connections, Direct Connect gateways, client VPN
endpoints, other TGWs (peering), Connect (SD-WAN) and network functions such as AWS Network Firewall.  More AWS services
may be eligible to be TGW attachments as time goes by.

### Routing Tables
One of the primary benefits of a TGW is the simplification of routing.  No need to maintain the mesh of networks and the
routing for it.  In the TGW model, attachments can propagate their routes (their CIDRs) into a TGW route table, so the
TGW knows which attachment to send traffic to. TGW uses a hub-and-spoke design, so routing tables are simplified
greatly.  Multiple route tables can live in a TGW.

Propagation only fills the TGW's route table, though.  Each VPC's own route tables still need static routes that send
traffic for the other networks to the TGW.

### CIDR Blocks
A TGW can have its own CIDR block, which AWS draws addresses from for some attachment types: a client VPN attachment
needs one (AWS takes two IPs per AZ in the region, per endpoint), and Connect attachments use it for their GRE tunnel
endpoints.  Ordinary traffic between attachments doesn't use it.  Note that the chosen CIDR block for the TGW cannot
overlap _any_ of the CIDR blocks of its attachments.

## Our TGW Architecture
At the time of this writing, we have a very simple networking architecture involving 2 VPCs and a client VPN.  All
traffic between our VPCs and VPN clients goes through the single TGW; internet traffic from the public subnets still goes
out through each VPC's internet gateway.

| Attachment Name | Type         | CIDR          |
|-----------------|--------------|---------------|
| main            | VPC          | 10.0.0.0/16   |
| shared-services | VPC          | 10.128.0.0/16 |
| client-vpn      | VPN Endpoint | 172.16.0.0/22 |

Given the above, our TGW CIDR block should avoid `10.0.0.0/8` because we reserve addresses in that space for our VPCs. 
It also cannot overlap the VPN connection pool.  We chose `172.20.0.0/24`.

Client VPN traffic through the TGW is not NATed, so it reaches the VPCs with the client's own `172.16.0.0/22` source
address from the VPN address pool.  That's why every VPC's security groups (`internal_cidrs`) and TGW routes include the
client pool as well as`10.0.0.0/8`.

We use the simplest routing scheme possible.  Our TGW has a default route table and each of our attachments propagates
(adds) their routes to it.  On the VPC side, the VPC module adds static routes for `transit_gateway_routed_cidrs`
(`10.0.0.0/8` and `172.16.0.0/22`) to every route table in each VPC, pointing at the TGW.

## AWS Documentation
- [What is a transit gateway?](https://docs.aws.amazon.com/vpc/latest/tgw/what-is-transit-gateway.html)
- [Client VPN attachments in AWS Transit Gateway](https://docs.aws.amazon.com/vpc/latest/tgw/tgw-client-vpn-attachments.html)
