#!/bin/bash
set -e

echo "======================================"
echo "   PPTP VPN Installer (/29 Public IP)"
echo "======================================"

# Detect server IP
SERVER_IP=$(hostname -I | awk '{print $1}')
echo "[*] ตรวจพบ Server IP: $SERVER_IP"

read -p "Enter Gateway IP (เช่น 69.197.191.57): " GW_IP
read -p "Enter Client IP Range (เช่น 69.197.191.59-62): " CLIENT_RANGE
read -p "How many VPN users do you want to add? " USER_COUNT
read -p "Enter network interface connected to Internet (e.g., eth0): " NET_IF

echo
echo ">>> ตรวจสอบว่า block /29 ถูก route มาหรือยัง..."
IFS='-' read STARTIP ENDIP <<< "$(echo $CLIENT_RANGE | sed 's/[^0-9]*//g')"
BASE=$(echo $CLIENT_RANGE | awk -F. '{print $1"."$2"."$3"."}')
for ip in $(seq ${STARTIP: -2} ${ENDIP: -2}); do
   ping -c1 -W1 $BASE$ip &>/dev/null \
   && echo "IP $BASE$ip ✅ reachable" \
   || echo "IP $BASE$ip ⚠️ not reachable"
done

echo
echo ">>> ติดตั้ง pptpd..."
apt update -y
apt install -y pptpd iptables-persistent curl

echo ">>> Config pptpd..."
cat > /etc/pptpd.conf <<EOF
option /etc/ppp/pptpd-options
logwtmp
localip $SERVER_IP
remoteip $CLIENT_RANGE
EOF

# Enable IP forwarding
sed -i 's/^#*net.ipv4.ip_forward=.*/net.ipv4.ip_forward=1/' /etc/sysctl.conf
sysctl -p

# PPTP options
cat > /etc/ppp/pptpd-options <<EOF
name pptpd
refuse-pap
refuse-chap
refuse-mschap
require-mschap-v2
require-mppe-128
ms-dns 8.8.8.8
ms-dns 1.1.1.1
proxyarp
lock
nobsdcomp
novj
novjccomp
nologfd
EOF

# Add users
echo ">>> กำหนด User/Password..."
> /etc/ppp/chap-secrets
for i in $(seq 1 $USER_COUNT); do
  read -p "Username $i: " U
  read -p "Password $i: " P
  read -p "Fixed IP (ต้องอยู่ใน $CLIENT_RANGE): " CIP
  echo "$U    pptpd    $P    $CIP" >> /etc/ppp/chap-secrets
done

# Restart service
systemctl restart pptpd
systemctl enable pptpd

# Configure iptables for routed /29
echo
echo ">>> ตั้งค่า firewall สำหรับ routed /29..."
iptables -F
iptables -t nat -F

# เปิด TCP 1723 + GRE
iptables -A INPUT -p tcp --dport 1723 -j ACCEPT
iptables -A INPUT -p gre -j ACCEPT

# สำหรับ routed /29 ไม่ทำ NAT แต่ทำ route ผ่าน interface
# ถ้า provider route block มาที่ server แล้ว ก็ไม่ต้อง MASQUERADE
# เพิ่ม FORWARD chain rules ให้ PPTP traffic ออก net interface
iptables -A FORWARD -i ppp+ -o $NET_IF -j ACCEPT
iptables -A FORWARD -i $NET_IF -o ppp+ -j ACCEPT

# Save iptables
netfilter-persistent save

echo
echo "======================================="
echo " PPTP VPN Setup Completed!"
echo "---------------------------------------"
echo " Server IP   : $SERVER_IP"
echo " Gateway     : $GW_IP"
echo " Client IPs  : $CLIENT_RANGE"
echo " Users added :"
cat /etc/ppp/chap-secrets
echo "---------------------------------------"
echo "Network interface used for internet: $NET_IF"
echo "======================================="
echo "ทดสอบ connect client และออก internet ได้เลย 🚀"
