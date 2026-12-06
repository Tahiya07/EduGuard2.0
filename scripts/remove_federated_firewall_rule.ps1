# Run in an elevated PowerShell window on the coordinator laptop.
Get-NetFirewallRule -DisplayName 'EduGuard Federated HTTPS (Private LAN)' -ErrorAction SilentlyContinue |
    Remove-NetFirewallRule
Write-Host 'Removed the EduGuard federated HTTPS firewall rule.'
