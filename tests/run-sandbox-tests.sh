#!/usr/bin/env bash
# Run the repository's DNS and Apache configs on a disposable Debian/Ubuntu host.
# Lab addresses are added to loopback. Needs root, bind9, bind9-dnsutils, apache2, openssl, curl.
# Do NOT run on a lab node. Usage: sudo ./tests/run-sandbox-tests.sh
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); chmod 755 "$T"
FAIL=0
check() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; else echo "FAIL  $1"; FAIL=1; fi; }
cleanup() {
    [[ -f $T/apache.pid ]] && kill "$(cat "$T/apache.pid")" 2>/dev/null
    kill "${P1:-0}" "${P2:-0}" 2>/dev/null
    for i in 20 21 30 31 32 33; do ip addr del 192.168.10.$i/32 dev lo 2>/dev/null; done
    rm -rf "$T"
}
trap cleanup EXIT
for i in 20 21 30 31 32 33; do ip addr add 192.168.10.$i/32 dev lo 2>/dev/null; done

# ---- DNS
mkdir -p "$T"/ns1/data "$T"/ns2/{data,slaves}
tsig-keygen -a hmac-sha256 bindkey > "$T/tsig.key"
for n in ns1 ns2; do
    src=dns-master; [[ $n == ns2 ]] && src=dns-slave
    sed -e "s#/etc/named/tsig.key#$T/tsig.key#" -e "s#\"/var/named\"#\"$T/$n\"#" \
        -e "s#/run/named/#$T/$n/#g" -e 's#127.0.0.1; 192#192#' \
        "$REPO/configs/$src/named.conf" > "$T/$n/named.conf"
    printf 'controls { };\n' >> "$T/$n/named.conf"
done
cp "$REPO"/configs/dns-master/zones/*.zone "$T/ns1/"
check "primary config and zones load" "named-checkconf -z $T/ns1/named.conf"
check "secondary config parses" "named-checkconf $T/ns2/named.conf"
named -f -c "$T/ns1/named.conf" >"$T/ns1.out" 2>&1 & P1=$!
sleep 2
named -f -c "$T/ns2/named.conf" >"$T/ns2.out" 2>&1 & P2=$!
sleep 4
q() { dig +short +time=2 +tries=1 "$@"; }
check "TSIG transfer creates all 3 zone files" "[[ \$(ls $T/ns2/slaves | wc -l) -eq 3 ]]"
check "secondary answers site1" "[[ \$(q @192.168.10.21 site1.example.local) == 192.168.10.30 ]]"
check "linuxclient forward record" "[[ \$(q @192.168.10.20 linuxclient.corp.example.local) == 192.168.10.101 ]]"
check "winclient reverse record" "[[ \$(q @192.168.10.21 -x 192.168.10.100) == winclient.corp.example.local. ]]"
check "AD LDAP SRV record" "q @192.168.10.21 SRV _ldap._tcp.dc._msdcs.corp.example.local | grep -q dc01"
check "unsigned zone transfer is refused" "dig +time=2 +tries=1 @192.168.10.20 example.local AXFR | grep -q 'Transfer failed'"
check "external recursion is refused" "dig +time=2 +tries=1 @192.168.10.20 example.com | grep -q 'status: REFUSED'"
sleep 1
check "detection script reports the refused transfer" "$REPO/detections/find-denied-transfers.sh $T/ns1/data/security.log"
kill "$P1"; wait "$P1" 2>/dev/null
check "secondary still answers with primary stopped" "[[ \$(q @192.168.10.21 app3.example.local) == 192.168.10.33 ]]"

# ---- Apache
mkdir -p "$T"/web/{logs,vhosts}
cp -r "$REPO"/configs/web-server/sites/. "$T/web/vhosts/"; chmod -R a+rX "$T/web"
openssl req -x509 -nodes -newkey rsa:3072 -sha256 -days 1 -keyout "$T/web/app3.key" -out "$T/web/app3.crt" \
    -subj "/CN=app3.example.local" -addext "subjectAltName=DNS:app3.example.local" 2>/dev/null
M=/usr/lib/apache2/modules
{
    echo "ServerRoot $T/web"; echo "PidFile $T/apache.pid"; echo "User www-data"; echo "Group www-data"
    for m in mpm_event authz_core dir mime ssl headers alias log_config socache_shmcb; do
        [[ -f $M/mod_$m.so ]] && echo "LoadModule ${m}_module $M/mod_$m.so"
    done
    echo "TypesConfig /etc/mime.types"; echo "DirectoryIndex index.html"; echo "Listen 80"; echo "Listen 443"
    sed -e "s#/var/www/vhosts#$T/web/vhosts#g" -e "s#/etc/pki/tls/certs/#$T/web/#" \
        -e "s#/etc/pki/tls/private/#$T/web/#" "$REPO/configs/web-server/vhost.conf"
    cat "$REPO/configs/web-server/zz-hardening.conf"
} > "$T/web/httpd.conf"
check "Apache config syntax" "apache2 -t -f $T/web/httpd.conf"
apache2 -f "$T/web/httpd.conf"; sleep 2
get() { curl -s --noproxy '*' --max-time 5 "$@"; }
for s in site1:30 site2:30 site3:30 app1:31 app2:32; do
    n=${s%:*}; ip=192.168.10.${s#*:}
    check "$n served over HTTP" "get --resolve $n.example.local:80:$ip http://$n.example.local/ | grep -q '$n.example.local'"
done
A="--resolve app3.example.local:443:192.168.10.33 --cacert $T/web/app3.crt"
check "app3 HTTPS validates against its certificate" "get $A https://app3.example.local/ | grep -q app3"
check "app3 HTTP redirects to HTTPS" "get -I --resolve app3.example.local:80:192.168.10.33 http://app3.example.local/ | grep -q '301'"
check "TLS 1.1 is rejected" "! get $A --tls-max 1.1 https://app3.example.local/"
check "server version is hidden" "get -I $A https://app3.example.local/ | grep -qi '^server: apache.\$'"
check "HSTS header sent" "get -I $A https://app3.example.local/ | grep -qi strict-transport-security"
check "TRACE is disabled" "[[ \$(get -o /dev/null -w '%{http_code}' -X TRACE http://192.168.10.30/) == 405 ]]"
exit $FAIL
