# Workflow

1. **Primary DNS**: ns1 serves `example.local`, `corp.example.local` and the reverse zone.
2. **TSIG transfer**: ns2 pulls all three zones using a shared HMAC-SHA256 key.
3. **AD forest**: dc01 hosts `corp.example.local` and relies on BIND for DNS.
4. **Web vhosts**: web01 serves three name-based and three IP-based sites; app3 uses TLS.
5. **Join clients**: winclient uses the Windows domain join; linuxclient uses `realm` and SSSD.
6. **Kerberos login**: users authenticate against dc01.
7. **HTTPS access**: clients resolve `app3.example.local` and connect over TLS.
8. **Failover test**: with ns1 unavailable, ns2 keeps answering.
