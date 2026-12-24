# Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `nslookup` times out once, then works | The first resolver is down and the client waits before trying the second | `timeout:2,attempts:2` DNS options (set by the scripts) |
| Zone files missing in `/var/named/slaves/` | TSIG key differs, or clocks differ by more than the TSIG fudge (300 s) | Recopy the key; check `chronyc tracking`; read `/var/named/data/security.log` |
| Zone change not on ns2 | Serial not raised | Increase the serial, run `rndc reload` on ns1 |
| `klist` times look hours off | dc01 and the client disagree on time or time zone | Set the correct time zone on dc01, then `w32tm /query /status` and `chronyc sources` |
| `realm join` cannot find the domain | SRV records unreachable | `dig SRV _ldap._tcp.dc._msdcs.corp.example.local` |
| Browser says "Not secure" on app3 | Self-signed certificate not trusted | Setup guide, step 7 |
| `.local` names resolve slowly or not at all | `.local` is reserved for multicast DNS | Ensure `hosts:` in `nsswitch.conf` reaches `dns`; see Lessons Learned |
| Web server has extra `192.168.98.x` addresses | NAT adapters still attached | Disconnect them; use one adapter with secondary addresses |
