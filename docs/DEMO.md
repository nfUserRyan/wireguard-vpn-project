# Demo notes

1. Server: `sudo wg show`, `sudo systemctl is-enabled wg-quick@wg0`, `sudo iptables -L WG_IN -n`
2. Server (two tabs): `sudo tcpdump -ni enp0s3 udp port 51820` and `sudo tcpdump -ni wg0 icmp`
3. Client: `sudo wg show`; `ping -c 3 10.8.0.1`; `ping -c 3 8.8.8.8`; `ip route get 8.8.8.8`; `ip route get 192.168.1.254`
4. Client kill switch: `sudo ip link set wg0 down; ping -c 2 -W 2 8.8.8.8` (rejected); restore with
   `sudo wg-quick down wg0 && sudo wg-quick up wg0`
5. Attacker: `sudo wg-quick up wg-bad; ping -c 3 -W 2 10.8.0.1; sudo wg show` (no handshake, 0 B received);
   cleanup `sudo wg-quick down wg-bad`
6. Server: `sudo dmesg | grep -E "wireguard|WG-"`

Add screenshots of each step to `docs/screenshots/`.
