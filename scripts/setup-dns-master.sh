#!/usr/bin/env bash
# Configure ns1 (BIND primary). Usage: sudo ./setup-dns-master.sh [interface]
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
IFACE=${1:-ens160}

dnf install -y bind bind-utils chrony firewalld
hostnamectl set-hostname ns1.example.local
set_network "$IFACE" "192.168.10.20/24" "192.168.10.20 192.168.10.21"
setup_time
open_services dns ssh

install -d -m 0750 -o root -g named /etc/named
if [[ ! -f /etc/named/tsig.key ]]; then
    (umask 027; tsig-keygen -a hmac-sha256 bindkey > /etc/named/tsig.key)
fi
chown root:named /etc/named/tsig.key
chmod 0640 /etc/named/tsig.key

backup /etc/named.conf
install -m 0640 -o root -g named "$REPO/configs/dns-master/named.conf" /etc/named.conf
install -m 0640 -o root -g named "$REPO"/configs/dns-master/zones/*.zone /var/named/

named-checkconf -z /etc/named.conf
restorecon -R /etc/named /etc/named.conf /var/named
systemctl enable named
systemctl restart named
echo "Done. Copy /etc/named/tsig.key to ns2 over SSH, then run setup-dns-slave.sh there."
