#!/usr/bin/env bash
# Configure web01 (Apache virtual hosts and TLS). Uses ONE adapter with four
# addresses. Usage: sudo ./setup-web.sh [interface]
# shellcheck source=scripts/lib.sh
source "$(dirname "$0")/lib.sh"
IFACE=${1:-ens160}

dnf install -y httpd mod_ssl openssl chrony firewalld
hostnamectl set-hostname web01.example.local
# Remove or disconnect the extra and NAT adapters in VMware before running this.
set_network "$IFACE" "192.168.10.30/24,192.168.10.31/24,192.168.10.32/24,192.168.10.33/24" \
    "192.168.10.20 192.168.10.21"
setup_time
open_services http https ssh

for s in site1 site2 site3 app1 app2 app3; do
    install -d -m 0755 "/var/www/vhosts/$s"
    install -m 0644 "$REPO/configs/web-server/sites/$s/index.html" "/var/www/vhosts/$s/index.html"
done
# Content stays owned by root so a compromised httpd process cannot rewrite it.
chown -R root:root /var/www/vhosts
restorecon -R /var/www/vhosts

if [[ ! -f /etc/pki/tls/private/app3.key ]]; then
    (umask 077; openssl req -x509 -nodes -newkey rsa:3072 -sha256 -days 365 \
        -keyout /etc/pki/tls/private/app3.key -out /etc/pki/tls/certs/app3.crt \
        -subj "/C=LK/L=Colombo/CN=app3.example.local" \
        -addext "subjectAltName=DNS:app3.example.local" \
        -addext "extendedKeyUsage=serverAuth")
    chmod 0644 /etc/pki/tls/certs/app3.crt
fi

install -m 0644 "$REPO/configs/web-server/vhost.conf" /etc/httpd/conf.d/vhost.conf
install -m 0644 "$REPO/configs/web-server/zz-hardening.conf" /etc/httpd/conf.d/zz-hardening.conf
apachectl configtest
systemctl enable httpd
systemctl restart httpd
echo "Done. Import /etc/pki/tls/certs/app3.crt as trusted on the clients."
