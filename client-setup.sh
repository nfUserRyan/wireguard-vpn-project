#!/bin/bash
# WireGuard CLIENT: kill switch + DNS-leak protection (full tunnel).
# Run inside the Client VM:  sudo bash /media/sf_Shared-VM/vpn-demo/client-setup.sh
set -u
[ "$(id -u)" = 0 ] || { echo "Run with sudo"; exit 1; }
CONF=/etc/wireguard/wg0.conf
[ -f "$CONF.bak" ] || cp -p "$CONF" "$CONF.bak"

cat > /etc/wireguard/client-up.sh << 'UP'
#!/bin/bash
# DNS-leak protection: wg-quick lets traffic to the local subnet bypass the tunnel,
# so force the DNS resolver(s) through wg0 explicitly.
for d in $(nmcli -t -f IP4.DNS dev show 2>/dev/null | cut -d: -f2); do
  ip route replace "$d/32" dev wg0
done
# Kill switch: anything not leaving via wg0 (and not WireGuard's own marked packets) is rejected.
FW=$(wg show wg0 fwmark); echo "$FW" > /run/wg-fw.mark
iptables -C OUTPUT ! -o wg0 -m mark ! --mark "$FW" -m addrtype ! --dst-type LOCAL -j REJECT 2>/dev/null || \
iptables -I OUTPUT 1 ! -o wg0 -m mark ! --mark "$FW" -m addrtype ! --dst-type LOCAL -j REJECT
exit 0
UP
cat > /etc/wireguard/client-down.sh << 'DOWN'
#!/bin/bash
FW=$(cat /run/wg-fw.mark 2>/dev/null || echo 0xca6c)
iptables -D OUTPUT ! -o wg0 -m mark ! --mark "$FW" -m addrtype ! --dst-type LOCAL -j REJECT 2>/dev/null
exit 0
DOWN
chmod 700 /etc/wireguard/client-up.sh /etc/wireguard/client-down.sh

python3 - << 'PY'
import re
p='/etc/wireguard/wg0.conf'
lines=[l for l in open(p).read().splitlines() if not re.match(r'\s*(PostUp|PostDown)\s*=',l)]
res=[];done=False
for l in lines:
    res.append(l)
    if not done and l.strip()=='[Interface]':
        res+=['PostUp = /etc/wireguard/client-up.sh','PostDown = /etc/wireguard/client-down.sh']; done=True
open(p,'w').write('\n'.join(res)+'\n')
PY
chmod 600 "$CONF"

wg-quick down wg0 2>/dev/null
wg-quick up wg0
sleep 2
echo; echo "=== wg ==="; wg show
echo "=== route to internet ==="; ip route get 8.8.8.8
echo "=== kill switch rule ==="; iptables -S OUTPUT | grep REJECT
echo "=== DNS servers (routed via wg0) ==="; nmcli -t -f IP4.DNS dev show | cut -d: -f2
