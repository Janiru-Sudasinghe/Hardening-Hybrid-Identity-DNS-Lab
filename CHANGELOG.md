# Changelog

## 2.0.0 - 2026-12-24
### Fixed
- DNS records for the clients: winclient is `.100` and linuxclient `.101` (were `.101`/`.102`).
- Missing Active Directory SRV and host records; removed the non-standard `_kerberos._udp.dc._msdcs`.
- Setup scripts that did not match the configs, and broken README links.
- Claims not supported by the evidence (air gap, trusted HTTPS lock, unused firewall ports).

### Security
- TSIG secret removed from files and screenshot; the key is now generated per install.
- DNS: recursion and default transfers disabled, version hidden, security logging added.
- Apache: TLS 1.2+, certificate with SAN, redirect, HSTS, headers, TRACE off, root-owned content.
- One web adapter with four addresses instead of four adapters.
- SSSD dynamic DNS updates off; optional login restriction by AD group.

### Added
- Scripts for ns2, dc01 and both clients; chrony config; web pages; detections; tests; docs; diagrams.

## 1.0.0 - 2025-12
- Original lab build.
