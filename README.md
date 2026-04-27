# P2P Baatein (Talk) 🗣️

A lightweight demonstration of Peer-to-Peer (P2P) communication using UDP. This project explores NAT traversal, STUN (Session Traversal Utilities for NAT), and various network scenarios to establish direct communication between nodes on the internet.

## 🌟 Overview

The goal of this project is to create a functional demo where two nodes can exchange UDP packets regardless of their network topology (behind NAT, CGNAT, or on the same LAN).

### How it works

1.  **Endpoint Discovery:** Each node uses a STUN server to discover its public IP address and port.
2.  **Listening:** Nodes listen on a fixed local port for incoming UDP traffic.
3.  **Hole Punching:** By sending packets to a target's public endpoint, nodes "punch a hole" in their respective firewalls/NATs, allowing return traffic.

[![](https://mermaid.ink/img/pako:eNqlU9FumzAU_ZUrPyUSyQwEMvxQqSyTWmnN0Nq-TLw45gasgs2MmbpF-feZpERRpuxh5QFh33POPcf47ojQBRJGOvzRoxK4krw0vMkVuKflxkohW64srB0Obv_ef3x6XsMjmp9orpDSXB0ra20RtAO-iTH4ogWvIdPGQkQpHWFDcXZzcybNjn1SqQqpSvg2uO3sEX8GmznWqH1B6FqtOoRJ1m9qKeA-Y0Pb6TVnK9mJYQMLeGN8VkWrpbJX0qT_SpO-L036rjTpf6S59U7cr72d6e1sw1UBnSwVrwcLkweuepf2PgN8FRVXJU5HLYPCgik3k4BSD4Ioci9Kz80ZWVYW9PZ03He6RmdNiWoQ_wAZOidPvH65uBKjqedVBhkXL2hhcod1racXpz0KXwOiKohHSiMLwqzp0SMNmoYPS7IbIDmxFTaYE-Y-t9oMP4jkau9Y7mp_17oZiUb3ZUXYltedW_Vtwe04RieIa4fmk-6VJSwODxKE7cgrYUHsz6kf0jBZ-vHHRbCIPfKLsCSYBwGNlmEcLSmNknDvkd-HpnQeJuEi8Re-IySumngEC2m1eTiO8mGi938Ahyg06w?type=png)](https://mermaid.live/edit#pako:eNqlU9FumzAU_ZUrPyUSyQwEMvxQqSyTWmnN0Nq-TLw45gasgs2MmbpF-feZpERRpuxh5QFh33POPcf47ojQBRJGOvzRoxK4krw0vMkVuKflxkohW64srB0Obv_ef3x6XsMjmp9orpDSXB0ra20RtAO-iTH4ogWvIdPGQkQpHWFDcXZzcybNjn1SqQqpSvg2uO3sEX8GmznWqH1B6FqtOoRJ1m9qKeA-Y0Pb6TVnK9mJYQMLeGN8VkWrpbJX0qT_SpO-L036rjTpf6S59U7cr72d6e1sw1UBnSwVrwcLkweuepf2PgN8FRVXJU5HLYPCgik3k4BSD4Ioci9Kz80ZWVYW9PZ03He6RmdNiWoQ_wAZOidPvH65uBKjqedVBhkXL2hhcod1racXpz0KXwOiKohHSiMLwqzp0SMNmoYPS7IbIDmxFTaYE-Y-t9oMP4jkau9Y7mp_17oZiUb3ZUXYltedW_Vtwe04RieIa4fmk-6VJSwODxKE7cgrYUHsz6kf0jBZ-vHHRbCIPfKLsCSYBwGNlmEcLSmNknDvkd-HpnQeJuEi8Re-IySumngEC2m1eTiO8mGi938Ahyg06w)

## 🛠️ Tech Stack

- **Language:** Go (Golang)
- **Infrastructure:** Terraform (AWS Provider)
- **Environment Management:** [mise](https://mise.jdx.dev/)

## 🚀 Getting Started

### Prerequisites

- Go 1.21+
- [mise](https://mise.jdx.dev/) installed (optional but recommended for infra tasks)
- Terraform (if running infrastructure tests)

### Running a Local Node

To start a node and discover your public endpoint:

```bash
go run src/stun.go -port 5000 -i 5
```

- `-port`: The local port to listen on (default: 5000).
- `-i`: Interval in seconds between sending packets (default: 5).

Once started, the application will:

1.  Print your public endpoint (IP:Port).
2.  Ask for a target `<ipv4>:<port>`.
3.  Start sending "Hello" packets to that target while listening for incoming messages.

## 🏗️ Infrastructure & Scenarios

Testing P2P logic often requires nodes in different network environments. This project includes Terraform scripts to spin up EC2 instances in a custom VPC.

### Managed Tasks (via mise)

- `mise run infra-up`: Initialize and apply Terraform to create testing nodes.
- `mise run infra-down`: Destroy the infrastructure.

### Scenarios Explored

See [PLAN.md](PLAN.md) for more details on:

- **LAN:** Same network, same subnet.
- **VLAN:** Same network, different subnets.
- **CGNAT:** Handling nodes behind Carrier-Grade NAT.
- **Symmetric NAT:** Challenges and traversal strategies.

## 🚧 Current Issues & Roadmap

- **NAT Hairpinning:** Many routers don't support hairpinning for UDP, making "Same Network" tests tricky if both nodes share the same public IP.
- **Signaling:** Currently, IP/Port exchange is manual. A central signaling server is planned (with privacy in mind).
- **IPv6:** Preference for IPv6 to avoid NAT complexities entirely.

---

_Created with ❤️ by Advik_
