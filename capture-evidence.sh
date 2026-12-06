#!/bin/bash
# SERVER: save two 20-second captures to the shared folder (open them in Wireshark).
OUT="$(dirname "$(readlink -f "$0")")"
WAN=$(ip -4 route show default | awk '{print $5; exit}')
echo "Capturing 20s - generate client traffic now..."
timeout 20 tcpdump -ni "$WAN" -w "$OUT/encrypted-on-wire.pcap" udp port 51820 2>/dev/null &
timeout 20 tcpdump -ni wg0 -w "$OUT/decrypted-inside-tunnel.pcap" 2>/dev/null &
wait
echo "Saved: encrypted-on-wire.pcap  decrypted-inside-tunnel.pcap"
