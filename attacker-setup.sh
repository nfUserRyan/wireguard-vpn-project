#!/bin/bash
# ATTACKER VM: prepare a WireGuard client with a key the server does NOT know.
# Run inside the Attacker VM:  sudo bash /media/sf_Shared-VM/vpn-demo/attacker-setup.sh
set -u
[ "$(id -u)" = 0 ] || { echo "Run with sudo"; exit 1; }
OUT="$(dirname "$(readlink -f "$0")")"
if ! command -v wg >/dev/null; then apt-get update -qq && apt-get install -y wireguard; fi
SPUB=$(cat "$OUT/server.pub"); SIP=$(cat "$OUT/server.ip")
umask 077; mkdir -p /etc/wireguard; cd /etc/wireguard
wg genkey | tee bad.key | wg pubkey > bad.pub
cat > wg-bad.conf << CONF
[Interface]
Address = 10.8.0.99/24
PrivateKey = $(cat bad.key)

[Peer]
PublicKey = $SPUB
Endpoint = $SIP:51820
AllowedIPs = 10.8.0.1/32
PersistentKeepalive = 5
CONF
echo "Attacker public key (NOT authorised on the server): $(cat bad.pub)"
echo "Server endpoint: $SIP:51820"
echo "Next: sudo wg-quick up wg-bad ; ping -c 3 10.8.0.1 ; sudo wg show"
