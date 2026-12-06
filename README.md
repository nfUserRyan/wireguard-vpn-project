# Self-Hosted WireGuard VPN: build, harden, attack-test

Individual security course project. A WireGuard VPN between three SEED Ubuntu 20.04 VMs
(VirtualBox NAT Network 10.0.2.0/24): Server, Client, Attacker. Tunnel subnet 10.8.0.0/24.

| VM | LAN IP | Tunnel IP | Role |
|---|---|---|---|
| Server | 10.0.2.15 | 10.8.0.1 | WireGuard gateway, NAT, firewall, logging |
| Client | 10.0.2.5 | 10.8.0.2 | Full-tunnel client with kill switch |
| Attacker | DHCP | 10.8.0.99 | Unauthorized peer (wrong key) |

## Requirements
- Three Ubuntu 20.04 VMs on one VirtualBox NAT Network, one VirtualBox shared folder visible to all
- `sudo`, internet access once (to `apt install wireguard`), a basic WireGuard key pair on Server and Client
- The Server and Client already have a working `/etc/wireguard/wg0.conf` (keys, `[Peer]`, `AllowedIPs`)

## Run
Scripts are idempotent and back up `wg0.conf` to `wg0.conf.bak`.
```
# Server
sudo bash server-setup.sh        # forwarding, NAT, firewall, logging, systemd enable, writes server.pub/server.ip
# Client
sudo bash client-setup.sh        # kill switch, DNS routes, restarts tunnel
# Attacker
sudo bash attacker-setup.sh      # generates an unauthorized key and wg-bad.conf
# Evidence (Server, while Client pings)
sudo bash capture-evidence.sh    # encrypted-on-wire.pcap and decrypted-inside-tunnel.pcap
```

## Demo
See `docs/DEMO.md`.

## Notes
- No private keys are stored in this repository. Never commit `/etc/wireguard/*.key`.
- Lab only. See the final report for limitations.
