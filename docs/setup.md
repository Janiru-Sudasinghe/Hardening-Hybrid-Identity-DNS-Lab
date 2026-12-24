# Setup guide

Build order matters: DNS first, because the domain controller and clients resolve through it.

## 0. Virtual machines
Create six VMs in VMware Workstation on one host-only network, `192.168.10.0/24`, with DHCP
disabled on that virtual network. Use a temporary NAT adapter only while installing packages,
then **disconnect it on every VM**. Clone this repository onto each Linux VM.

## 1. ns1
```bash
sudo ./scripts/setup-dns-master.sh ens160
```
Check: `dig @192.168.10.20 site1.example.local +short` returns `192.168.10.30`.

## 2. ns2
Copy the key over SSH (never through Git), then run the script.
```bash
sudo scp root@192.168.10.20:/etc/named/tsig.key /root/tsig.key
sudo ./scripts/setup-dns-slave.sh /root/tsig.key ens160
sudo shred -u /root/tsig.key
```
Check: `ls -l /var/named/slaves/` lists three zone files.

## 3. dc01 (elevated PowerShell)
```powershell
.\scripts\configure-dc01.ps1 -Stage 1   # run again after the rename restart
.\scripts\configure-dc01.ps1 -Stage 2   # after the promotion restart
```
Then compare `C:\Windows\System32\config\netlogon.dns` with
`configs/dns-master/zones/for.corp.example.local.zone`. Add any record you need that is missing
(including the domain-GUID records, which are unique to your forest), raise the serial and run
`rndc reload` on ns1.

Check: `nslookup -type=SRV _ldap._tcp.dc._msdcs.corp.example.local`.

## 4. web01
Keep one adapter; remove the other three and any NAT adapter.
```bash
sudo ./scripts/setup-web.sh ens160
```
Check: `apachectl -S` lists the virtual hosts.

## 5. linuxclient
```bash
sudo ./scripts/join-linux-client.sh ens160            # any domain user may log in
sudo ./scripts/join-linux-client.sh ens160 WebAdmins  # or: only members of one AD group
```
Check: `id student1@corp.example.local`.

## 6. winclient (elevated PowerShell)
```powershell
.\scripts\join-winclient.ps1
```
Check: log in as `CORP\student1` and run `whoami`.

## 7. Trust the app3 certificate
Copy `/etc/pki/tls/certs/app3.crt` (the public certificate only) to the clients.
```powershell
Import-Certificate -FilePath .\app3.crt -CertStoreLocation Cert:\LocalMachine\Root
```
```bash
sudo cp app3.crt /etc/pki/ca-trust/source/anchors/ && sudo update-ca-trust
```
Firefox may need `security.enterprise_roots.enabled` or a manual import.
