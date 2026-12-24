#!/usr/bin/env bash
# List refused DNS zone transfers from the BIND security log.
# Exit status 0 = at least one found, 1 = none.
# Usage: ./find-denied-transfers.sh [/var/named/data/security.log]
grep -E "zone transfer '[^']+' denied" "${1:-/var/named/data/security.log}"
