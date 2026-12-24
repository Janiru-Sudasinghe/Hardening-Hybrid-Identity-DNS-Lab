# Set the Windows 10 client address and join the domain (elevated PowerShell).
#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'
if (-not (Get-NetIPAddress -IPAddress 192.168.10.100 -ErrorAction SilentlyContinue)) {
    New-NetIPAddress -InterfaceAlias 'Ethernet0' -IPAddress 192.168.10.100 -PrefixLength 24 | Out-Null
}
Set-DnsClientServerAddress -InterfaceAlias 'Ethernet0' -ServerAddresses 192.168.10.20, 192.168.10.21
Add-Computer -DomainName corp.example.local -NewName winclient -Credential (Get-Credential CORP\Administrator) -Restart
