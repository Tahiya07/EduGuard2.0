# Run in an elevated PowerShell window on the coordinator laptop.
$ErrorActionPreference = 'Stop'
New-NetFirewallRule -DisplayName 'EduGuard Federated HTTPS (Private LAN)' -Direction Inbound `
    -Action Allow -Protocol TCP -LocalPort 443 -Profile Private -RemoteAddress LocalSubnet | Out-Null
Write-Host 'Allowed HTTPS from the local subnet on the Windows Private network profile.'
