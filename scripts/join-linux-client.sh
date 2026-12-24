#!/usr/bin/env bash
# Join linuxclient to the domain.
# Usage: sudo ./join-linux-client.sh [interface] [ad-group-allowed-to-log-in]
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
IFACE=${1:-ens160}
GROUP=${2:-}

dnf install -y realmd sssd oddjob oddjob-mkhomedir adcli samba-common-tools \
    krb5-workstation chrony bind-utils
hostnamectl set-hostname linuxclient.corp.example.local
set_network "$IFACE" "192.168.10.101/24" "192.168.10.20 192.168.10.21"
setup_time

backup /etc/krb5.conf
install -m 0644 "$REPO/configs/linux-client/krb5.conf" /etc/krb5.conf
# realm join prompts for the password; it is never stored in this script.
realm list | grep -q '^corp.example.local' || realm join --user=Administrator corp.example.local
install -m 0600 -o root -g root "$REPO/configs/linux-client/sssd.conf" /etc/sssd/sssd.conf
authselect select sssd with-mkhomedir --force
systemctl enable --now oddjobd
systemctl restart sssd
if [[ -n $GROUP ]]; then
    realm deny --all
    realm permit -g "$GROUP@corp.example.local"
fi
realm list
