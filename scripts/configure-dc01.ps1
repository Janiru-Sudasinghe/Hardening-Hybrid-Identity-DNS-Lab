<#
  Domain controller setup. Run in an elevated PowerShell, one stage at a time.
  Stage 1: address, name, AD DS forest without Microsoft DNS (reboots).
  Stage 2: OUs, test users and time source.
#>
#Requires -RunAsAdministrator
param([Parameter(Mandatory)][ValidateSet(1, 2)][int]$Stage)
$ErrorActionPreference = 'Stop'

if ($Stage -eq 1) {
    if (-not (Get-NetIPAddress -IPAddress 192.168.10.10 -ErrorAction SilentlyContinue)) {
        New-NetIPAddress -InterfaceAlias 'Ethernet0' -IPAddress 192.168.10.10 -PrefixLength 24 | Out-Null
    }
    Set-DnsClientServerAddress -InterfaceAlias 'Ethernet0' -ServerAddresses 192.168.10.20, 192.168.10.21
    if ($env:COMPUTERNAME -ne 'dc01') {
        Rename-Computer -NewName dc01
        Write-Warning 'Restart, then run stage 1 again.'
        return
    }
    Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
    Install-ADDSForest -DomainName corp.example.local -DomainNetbiosName CORP -InstallDns:$false `
        -SafeModeAdministratorPassword (Read-Host 'DSRM password' -AsSecureString)
}
else {
    $root = 'DC=corp,DC=example,DC=local'
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq 'OU=Workstations,$root'")) {
        New-ADOrganizationalUnit -Name Workstations -Path $root
        New-ADOrganizationalUnit -Name Users -Path "OU=Workstations,$root"
    }
    foreach ($name in 'Student1', 'Student2') {
        if (-not (Get-ADUser -Filter "SamAccountName -eq '$name'")) {
            New-ADUser -Name $name -SamAccountName $name -Enabled $true `
                -UserPrincipalName "$name@corp.example.local" `
                -Path "OU=Users,OU=Workstations,$root" `
                -AccountPassword (Read-Host "Password for $name" -AsSecureString)
        }
    }
    Set-ADDefaultDomainPasswordPolicy -Identity corp.example.local -MinPasswordLength 12 `
        -ComplexityEnabled $true -LockoutThreshold 5 `
        -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00
    # Isolated network: the DC is the authoritative clock for every node.
    w32tm /config /syncfromflags:no /reliable:yes /update
    Restart-Service w32time
}
