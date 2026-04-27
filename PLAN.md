# P2P Baatein

## FEATURES

1. Allow local discovery. (broadcasting a udp packet on the local network.)

## ISSUES

1. Most routers do NOT support NAT hairpinning properly, especially for UDP. (Both routers behind the same ISP exit node, test on different ISP for now.)

## What?

transfer data between two any two clients on the internet.

- every user registers on a central signalling server? (privacy issue, central point of failure)
- every user has a unique hash id which is derived from sha512(iface mac + )

## How?

1. Signalling Server, to share connection information and to help with NAT Traversal.

### Same Network, Same Subnet (LAN)

### Same Network, Different Subnet (VLAN)

### Different Network, One of them behind CGNAT

### Different Network, Both of them behind CGNAT

#### NAT Traversal

How?

1. STUN
1. UDP Punch-holing
1. TCP Punch-holing
1. TURN (Relay) - nope

Where?

1. Full cone NAT

1. Restricted NAT

1. Symmetric NAT

## Firewall???

firewall is annoying, use port 443, outbound connections only (whenever possible)

## IPv6

preffered. no nat, no bullshit.

## FAQ

Q. What if the user changes networks mid-conversation?
A. User should know better. I don't want to deal with this, yet.

Q. Group Chat?
A. Out of scope.
