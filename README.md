# Hybrid Identity and DNS Hardening Lab

> A six-VM lab where Windows and Linux authenticate against Active Directory, DNS runs on redundant BIND servers with TSIG-protected transfers, and Apache hosts six virtual sites.

![Status: lab complete](https://img.shields.io/badge/lab-complete-success) ![CentOS Stream 9](https://img.shields.io/badge/CentOS_Stream-9-262577) ![Windows Server 2022](https://img.shields.io/badge/Windows_Server-2022-0078d4) ![BIND 9](https://img.shields.io/badge/BIND-9-blue) ![License: MIT](https://img.shields.io/badge/license-MIT-green)

![Animated project flow](assets/diagrams/flow.svg)

## Table of Contents
- [Overview](#overview)
- [Objectives](#objectives)
- [Architecture](#architecture)
- [Workflow](#workflow)
- [Tech Stack](#tech-stack)
- [Repository Structure](#repository-structure)
- [Prerequisites](#prerequisites)
- [Setup Guide](#setup-guide)
- [Configuration](#configuration)
- [Usage](#usage)
- [Detections and MITRE ATT&CK Mapping](#detections-and-mitre-attck-mapping)
- [Testing and Results](#testing-and-results)
- [Screenshots and Demo](#screenshots-and-demo)
- [Troubleshooting](#troubleshooting)
- [Security and Ethics](#security-and-ethics)
- [Lessons Learned](#lessons-learned)
- [Roadmap](#roadmap)
- [References](#references)
- [Author](#author)
- [License](#license)

## Overview
Mixed Windows and Linux networks need one place for identity and name resolution that survives the loss of a DNS server. This individual project, designed and built by Janiru Sudasinghe, implements that in an isolated virtual lab.

The lab was built and its screenshots captured in December 2025. In December 2026 the configuration was reviewed and hardened. **The screenshots show the original build; the files in `configs/` and `scripts/` are the hardened revision**, tested as described under [Testing and Results](#testing-and-results) and not yet redeployed to the VMs.

## Objectives
- Authenticate Windows 10 and CentOS clients against one Active Directory domain.
- Serve DNS from two BIND servers instead of Microsoft DNS.
- Allow zone transfers only with a TSIG key.
- Host three name-based and three IP-based virtual hosts, one with TLS.
- Keep name resolution working when the primary DNS server is unavailable.

## Architecture
![Animated 3D architecture diagram](assets/diagrams/architecture.svg)

All hosts share one host-only network, `192.168.10.0/24`. The platforms in the diagram are roles, not separate subnets.

| Component | Role | Address | Version |
|---|---|---|---|
| dc01 | AD DS, Kerberos KDC, LDAP, time source | 192.168.10.10 | Windows Server 2022 (10.0.20348.587) |
| ns1 | BIND primary | 192.168.10.20 | CentOS Stream 9 |
| ns2 | BIND secondary | 192.168.10.21 | CentOS Stream 9 |
| web01 | Apache HTTPD | 192.168.10.30 to .33 | CentOS Stream 9 |
| winclient | Domain member | 192.168.10.100 | Windows 10 Pro 21H2 |
| linuxclient | Domain member (SSSD) | 192.168.10.101 | CentOS Stream 9 |

## Workflow
![Animated 3D workflow diagram](assets/diagrams/workflow.svg)

1. **Primary DNS:** ns1 serves the forward, AD and reverse zones.
2. **TSIG transfer:** ns2 copies them using a shared HMAC-SHA256 key.
3. **AD forest:** dc01 runs `corp.example.local` with DNS on BIND.
4. **Web vhosts:** web01 publishes six sites.
5. **Join clients:** both clients join the domain.
6. **Kerberos login:** domain users sign in.
7. **HTTPS access:** clients open `https://app3.example.local`.
8. **Failover test:** ns2 answers while ns1 is unavailable.

## Tech Stack
| Tool | Version | Purpose |
|---|---|---|
| VMware Workstation | Not recorded | Virtualisation |
| CentOS Stream | 9 | DNS, web and Linux client hosts |
| Windows Server | 2022 | Domain controller |
| Windows 10 Pro | 21H2 | Windows client |
| BIND | 9.16.23 (seen on the Linux client tools) | Authoritative DNS |
| Apache HTTPD with mod_ssl | CentOS Stream 9 package | Virtual hosting and TLS |
| SSSD, realmd, adcli | CentOS Stream 9 packages | Linux domain join |
| chrony, firewalld | CentOS Stream 9 packages | Time and host firewall |

## Repository Structure
```text
.
├── README.md, LICENSE, SECURITY.md, CHANGELOG.md, .gitignore
├── assets/
│   ├── diagrams/        animated SVGs and their JSON specs
│   ├── screenshots/     sanitised lab evidence
│   └── demo/            no recording (see note inside)
├── configs/
│   ├── dns-master/      named.conf, zones/, tsig.key.example
│   ├── dns-slave/       named.conf
│   ├── web-server/      vhost.conf, zz-hardening.conf, sites/
│   ├── linux-client/    krb5.conf, sssd.conf
│   ├── common/          chrony.conf
│   └── windows/         note pointing to the PowerShell scripts
├── detections/          refused zone transfer: shell check and Sigma rule
├── scripts/             one setup script per host
├── docs/                setup, workflow, troubleshooting
└── tests/               sandbox test script and results
```

## Prerequisites
- A host able to run six VMs (the Windows client was given 4 GB RAM and 2 processors).
- VMware Workstation or an equivalent hypervisor with a host-only network.
- Installation media and licences for CentOS Stream 9, Windows Server 2022 and Windows 10 Pro.
- Basic knowledge of DNS, Active Directory and the Linux command line.

## Setup Guide
Follow [docs/setup.md](docs/setup.md). Order: ns1, ns2, dc01, web01, linuxclient, winclient, certificate trust. Each step ends with a check.

## Configuration
| File | Controls | Key settings |
|---|---|---|
| [dns-master/named.conf](configs/dns-master/named.conf) | Primary DNS | No recursion, TSIG-only transfers, security log |
| [dns-master/zones/](configs/dns-master/zones/) | Zone data | Host, PTR, delegation and AD SRV records |
| [dns-slave/named.conf](configs/dns-slave/named.conf) | Secondary DNS | No outgoing transfers, signed notify only |
| [web-server/vhost.conf](configs/web-server/vhost.conf) | Virtual hosts | TLS 1.2 and 1.3, redirect, HSTS |
| [web-server/zz-hardening.conf](configs/web-server/zz-hardening.conf) | Server hardening | Hidden version, TRACE off, security headers |
| [linux-client/sssd.conf](configs/linux-client/sssd.conf) | AD identity | AD access provider, limited offline logins |
| [linux-client/krb5.conf](configs/linux-client/krb5.conf) | Kerberos | Realm and KDC |
| [common/chrony.conf](configs/common/chrony.conf) | Time | Sync from dc01 |

## Usage
```bash
dig @192.168.10.21 site1.example.local +short   # ask the secondary
ssh student1@corp.example.local@linuxclient.corp.example.local
curl https://app3.example.local/                # after trusting the certificate
sudo ./detections/find-denied-transfers.sh      # on ns1 or ns2
```

## Detections and MITRE ATT&CK Mapping
| Detection | Data source | Technique ID | Tested result |
|---|---|---|---|
| [Refused zone transfer (shell)](detections/find-denied-transfers.sh) | BIND security log | [T1590.002](https://attack.mitre.org/techniques/T1590/002/) | Found the refused AXFR in the sandbox test |
| [Refused zone transfer (Sigma)](detections/dns-zone-transfer-denied.yml) | BIND logs | T1590.002 | Not loaded into a SIEM |

## Testing and Results
**Lab observations, December 2025 (original configuration)**

| Test | Expected | Actual | Evidence |
|---|---|---|---|
| Zone transfer to ns2 | Three zone files | Three files created | [view](assets/screenshots/slave-dns-1-2.png) |
| Forward and reverse lookup | Correct answers | Correct | [view](assets/screenshots/master-dns-1-5.png) |
| Lookups from dc01 | Answered by BIND | Answered by ns1 | [view](assets/screenshots/win-server-1-1.png) |
| Windows domain login | `corp\student1` | `corp\student1` | [view](assets/screenshots/win-client-1-0.png) |
| Linux domain join | `kerberos-member` | `kerberos-member` | [view](assets/screenshots/linux-client-1-1.png) |
| Kerberos ticket and login | TGT issued, shell opens | Both worked; ticket times were hours off the client clock | [view](assets/screenshots/linux-client-1-2.png) |
| Lookup answered by ns2 | Correct answer | Correct; one earlier lookup timed out | [view](assets/screenshots/linux-client-1-3.png) |
| HTTPS to app3 | Page loads | Loads, with a certificate warning | [view](assets/screenshots/win-client-1-1.png) |

**Sandbox tests, 24 December 2026 (hardened files):** 23 of 23 passed, covering TSIG transfer, refusal of unsigned transfers and recursion, answers with the primary stopped, virtual hosts, TLS and headers. Details and limits are in [tests/](tests/README.md).

## Screenshots and Demo
Evidence from the original build. No demo recording exists.

<details>
<summary><b>Primary DNS</b></summary>
<br>

**ns1 address**

![ns1 address](assets/screenshots/master-dns-1-0.png)

**example.local zone**

![example.local zone](assets/screenshots/master-dns-1-1.png)

**corp.example.local zone**

![corp.example.local zone](assets/screenshots/master-dns-1-2.png)

**Reverse zone**

![Reverse zone](assets/screenshots/master-dns-1-3.png)

**TSIG key and zones (secret redacted)**

![TSIG key and zones (secret redacted)](assets/screenshots/master-dns-1-4.png)

**Forward and reverse lookup**

![Forward and reverse lookup](assets/screenshots/master-dns-1-5.png)

</details>

<details>
<summary><b>Secondary DNS</b></summary>
<br>

**ns2 address**

![ns2 address](assets/screenshots/slave-dns-1-0.png)

**Secondary zone definitions**

![Secondary zone definitions](assets/screenshots/slave-dns-1-1.png)

**Transferred zone files and lookup**

![Transferred zone files and lookup](assets/screenshots/slave-dns-1-2.png)

</details>

<details>
<summary><b>Web server</b></summary>
<br>

**Name-based virtual hosts**

![Name-based virtual hosts](assets/screenshots/web-server-1-0.png)

**IP-based and TLS virtual hosts**

![IP-based and TLS virtual hosts](assets/screenshots/web-server-1-1.png)

**Four adapters, including NAT addresses (since fixed)**

![Four adapters, including NAT addresses (since fixed)](assets/screenshots/web-server-1-2.png)

**site1 in Firefox**

![site1 in Firefox](assets/screenshots/web-server-1-3.png)

**app1 in Firefox**

![app1 in Firefox](assets/screenshots/web-server-1-4.png)

**app3 over HTTPS with certificate warning**

![app3 over HTTPS with certificate warning](assets/screenshots/web-server-1-5.png)

</details>

<details>
<summary><b>Domain controller</b></summary>
<br>

**Address and external DNS servers**

![Address and external DNS servers](assets/screenshots/win-server-1-0.png)

**Lookups through BIND**

![Lookups through BIND](assets/screenshots/win-server-1-1.png)

**Users and organisational units**

![Users and organisational units](assets/screenshots/win-server-1-2.png)

</details>

<details>
<summary><b>Windows client</b></summary>
<br>

**Domain membership and whoami**

![Domain membership and whoami](assets/screenshots/win-client-1-0.png)

**app3 in Edge: certificate not trusted**

![app3 in Edge: certificate not trusted](assets/screenshots/win-client-1-1.png)

**Address and DNS servers**

![Address and DNS servers](assets/screenshots/win-client-1-2.png)

</details>

<details>
<summary><b>Linux client</b></summary>
<br>

**Address**

![Address](assets/screenshots/linux-client-1-0.png)

**realm join and realm list**

![realm join and realm list](assets/screenshots/linux-client-1-1.png)

**ID mapping, Kerberos ticket, domain login**

![ID mapping, Kerberos ticket, domain login](assets/screenshots/linux-client-1-2.png)

**Lookups answered by ns1 and ns2**

![Lookups answered by ns1 and ns2](assets/screenshots/linux-client-1-3.png)

**Reverse lookup answered by ns2**

![Reverse lookup answered by ns2](assets/screenshots/linux-client-1-4.png)

</details>

## Troubleshooting
See [docs/troubleshooting.md](docs/troubleshooting.md) for the full table.

| Symptom | Cause | Fix |
|---|---|---|
| Transfer fails | Key mismatch or clock skew | Recopy the key, check `chronyc tracking` |
| "Not secure" on app3 | Untrusted certificate | Import `app3.crt` |
| First lookup times out | Primary down | Short resolver timeout |

## Security and Ethics
- Lab only, on systems I own, using private addresses and test accounts.
- No passwords or keys are in the current files. An earlier TSIG secret was committed to this repository's history, so **it is treated as compromised and must not be reused**.
- Screenshots are sanitised as listed in [assets/screenshots](assets/screenshots/README.md).
- See [SECURITY.md](SECURITY.md) to report a problem.

## Lessons Learned
Findings from reviewing the build:
- Documentation drifts from reality: the client addresses in DNS and the diagram did not match the hosts.
- A secret pasted into a config, a script or a screenshot is published three times over.
- Extra adapters quietly break isolation: web01 still held NAT addresses.
- A self-signed certificate encrypts traffic but gives no trust until clients import it.

Limitations:
- `.local` is reserved for multicast DNS; a new build should use a subdomain of an owned domain or `home.arpa`.
- AD DNS records are maintained by hand because dynamic updates are off.
- Single domain controller, so authentication has no redundancy.
- DNS answers are not signed with DNSSEC, and HTTP sites other than app3 are unencrypted.

## Roadmap
- [ ] Redeploy the hardened files to the VMs, rotate the TSIG key and capture new evidence
- [ ] Verify dc01 time zone and time sync
- [ ] Replace the self-signed certificate with an internal CA
- [ ] Add a second domain controller
- [ ] Forward BIND and Apache logs to a SIEM and test the Sigma rule

## References
- [BIND 9 Administrator Reference Manual](https://bind9.readthedocs.io/)
- [Apache HTTP Server documentation](https://httpd.apache.org/docs/2.4/)
- [SSSD documentation](https://sssd.io/docs/introduction.html)
- [MITRE ATT&CK T1590.002](https://attack.mitre.org/techniques/T1590/002/)
- [RFC 8945: TSIG](https://www.rfc-editor.org/rfc/rfc8945)
- [RFC 6762: Multicast DNS](https://www.rfc-editor.org/rfc/rfc6762)

## Author
**Janiru Sudasinghe**: [GitHub](https://github.com/Janiru-Sudasinghe) · [LinkedIn](https://www.linkedin.com/in/janiru-sudasinghe/)

## License
Released under the [MIT License](LICENSE).
