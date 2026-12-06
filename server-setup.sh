#!/bin/bash
# WireGuard SERVER: persistence + firewall hardening + logging.
# Run inside the Server VM:  sudo bash /media/sf_Shared-VM/vpn-demo/server-setup.sh
set -u
[ "$(id -u)" = 0 ] || { echo "Run with sudo"; exit 1; }
OUT="$(dirname "$(readlink -f "$0")")"
CONF=/etc/wireguard/wg0.conf
[ -f "$CONF.bak" ] || cp -p "$CONF" "$CONF.bak"

cat > /etc/wireguard/fw-up.sh << 'FWUP'
#!/bin/bash
# Runs when wg0 comes up (PostUp): routing, NAT, inbound hardening, logging.
NET=10.8.0.0/24
WAN=$(ip -4 route show default | awk '{print $5; exit}'); [ -z "$WAN" ] && WAN=enp0s3
sysctl -qw net.ipv4.ip_forward=1
# --- gateway: NAT + forwarding (Docker leaves FORWARD policy at DROP) ---
iptables -t nat -C POSTROUTING -s $NET -o $WAN -j MASQUERADE 2>/dev/null || iptables -t nat -A POSTROUTING -s $NET -o $WAN -j MASQUERADE
iptables -C FORWARD -i wg0 -j ACCEPT 2>/dev/null || iptables -I FORWARD 1 -i wg0 -j ACCEPT
iptables -C FORWARD -o wg0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT 2>/dev/null || iptables -I FORWARD 2 -o wg0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
# --- inbound hardening: only UDP 51820 (plus VPN traffic) is accepted ---
iptables -N WG_IN 2>/dev/null; iptables -F WG_IN
iptables -A WG_IN -i lo -j ACCEPT
iptables -A WG_IN -i wg0 -j ACCEPT
iptables -A WG_IN -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
iptables -A WG_IN -p udp --sport 67 --dport 68 -j ACCEPT
iptables -A WG_IN -p udp --dport 51820 -m limit --limit 10/min --limit-burst 5 -j LOG --log-prefix "WG-HANDSHAKE-IN: "
iptables -A WG_IN -p udp --dport 51820 -j ACCEPT
iptables -A WG_IN -m limit --limit 6/min -j LOG --log-prefix "WG-BLOCKED: "
iptables -A WG_IN -j DROP
iptables -C INPUT -j WG_IN 2>/dev/null || iptables -I INPUT 1 -j WG_IN
# --- logging: kernel WireGuard handshake messages go to dmesg ---
[ -w /sys/kernel/debug/dynamic_debug/control ] && echo 'module wireguard +p' > /sys/kernel/debug/dynamic_debug/control
exit 0
FWUP

cat > /etc/wireguard/fw-down.sh << 'FWDOWN'
#!/bin/bash
NET=10.8.0.0/24
WAN=$(ip -4 route show default | awk '{print $5; exit}'); [ -z "$WAN" ] && WAN=enp0s3
iptables -D INPUT -j WG_IN 2>/dev/null; iptables -F WG_IN 2>/dev/null; iptables -X WG_IN 2>/dev/null
iptables -t nat -D POSTROUTING -s $NET -o $WAN -j MASQUERADE 2>/dev/null
iptables -D FORWARD -i wg0 -j ACCEPT 2>/dev/null
iptables -D FORWARD -o wg0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT 2>/dev/null
exit 0
FWDOWN
chmod 700 /etc/wireguard/fw-up.sh /etc/wireguard/fw-down.sh

# Put PostUp/PostDown into wg0.conf (idempotent)
python3 - << 'PY'
import re
p='/etc/wireguard/wg0.conf'
lines=[l for l in open(p).read().splitlines() if not re.match(r'\s*(PostUp|PostDown)\s*=',l)]
res=[];done=False
for l in lines:
    res.append(l)
    if not done and l.strip()=='[Interface]':
        res+=['PostUp = /etc/wireguard/fw-up.sh','PostDown = /etc/wireguard/fw-down.sh']; done=True
open(p,'w').write('\n'.join(res)+'\n')
PY
chmod 600 "$CONF"

# Start now AND at every boot via systemd
wg-quick down wg0 2>/dev/null
systemctl enable wg-quick@wg0 >/dev/null 2>&1
systemctl restart wg-quick@wg0
sleep 1

# Share facts with the Attacker VM script
wg show wg0 public-key > "$OUT/server.pub"
WAN=$(ip -4 route show default | awk '{print $5; exit}')
ip -4 -br a show "$WAN" | awk '{print $3}' | cut -d/ -f1 > "$OUT/server.ip"

echo; echo "=== service ==="; systemctl is-enabled wg-quick@wg0; systemctl is-active wg-quick@wg0
echo "=== wg ==="; wg show
echo "=== ip_forward ==="; sysctl net.ipv4.ip_forward
echo "=== inbound firewall (WG_IN) ==="; iptables -S WG_IN
echo "Server IP: $(cat "$OUT/server.ip")"
