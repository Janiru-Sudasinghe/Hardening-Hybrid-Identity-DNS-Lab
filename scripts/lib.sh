# shellcheck shell=bash
# Shared helpers, sourced by the setup scripts.
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }

backup() { if [[ -f $1 && ! -f $1.orig ]]; then cp -a "$1" "$1.orig"; fi; }

# set_network IFACE "ADDR/24[,ADDR/24...]" "DNS1 DNS2"
set_network() {
    local con
    con=$(nmcli -g GENERAL.CONNECTION device show "$1")
    nmcli con mod "$con" ipv4.method manual ipv4.addresses "$2" ipv4.dns "$3" \
        ipv4.dns-options "timeout:2,attempts:2" ipv4.gateway "" ipv6.method link-local
    nmcli con up "$con"
}

setup_time() {
    backup /etc/chrony.conf
    install -m 0644 "$REPO/configs/common/chrony.conf" /etc/chrony.conf
    systemctl enable chronyd
    systemctl restart chronyd
}

open_services() {
    systemctl enable --now firewalld
    local s
    for s in "$@"; do firewall-cmd --permanent --add-service="$s"; done
    firewall-cmd --reload
}
