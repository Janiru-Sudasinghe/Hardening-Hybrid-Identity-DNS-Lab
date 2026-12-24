#!/usr/bin/env bash
# Configure ns2 (BIND secondary).
# Usage: sudo ./setup-dns-slave.sh /path/to/tsig.key [interface]
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
KEY=${1:?path to the tsig.key copied from ns1}
IFACE=${2:-ens160}

dnf install -y bind bind-utils chrony firewalld
hostnamectl set-hostname ns2.example.local
set_network "$IFACE" "192.168.10.21/24" "192.168.10.20 192.168.10.21"
setup_time
open_services dns ssh

install -d -m 0750 -o root -g named /etc/named
install -m 0640 -o root -g named "$KEY" /etc/named/tsig.key
backup /etc/named.conf
install -m 0640 -o root -g named "$REPO/configs/dns-slave/named.conf" /etc/named.conf

named-checkconf /etc/named.conf
restorecon -R /etc/named /etc/named.conf
systemctl enable named
systemctl restart named
echo "Done. Check: ls -l /var/named/slaves/"
