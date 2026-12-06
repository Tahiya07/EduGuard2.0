param(
    [Parameter(Mandatory = $true)][string]$CoordinatorHost,
    [string]$Caddyfile = (Join-Path $PSScriptRoot '..\..\deploy\federated\Caddyfile.example')
)

$ErrorActionPreference = 'Stop'
$hostname = $CoordinatorHost.Trim().TrimEnd('.')
if ($hostname -notmatch '^[A-Za-z0-9.-]+$' -or $hostname -match '^\d+\.\d+\.\d+\.\d+$') {
    throw 'Use a DNS hostname for the coordinator so the certificate can be checked against a DNS SAN.'
}
$packageRoot = Split-Path -Parent $PSScriptRoot
$bundledCaddy = Join-Path $packageRoot 'proxy\caddy.exe'
$caddyCommand = Get-Command caddy -ErrorAction SilentlyContinue
$caddyExe = if (Test-Path -LiteralPath $bundledCaddy) { $bundledCaddy } elseif ($caddyCommand) { $caddyCommand.Source } else { $null }
if (-not $caddyExe) { throw 'The packaged Caddy executable is missing.' }
$env:EDUGUARD_COORDINATOR_HOST = $hostname
& $caddyExe validate --config $Caddyfile --adapter caddyfile
if ($LASTEXITCODE -ne 0) { throw 'Caddy configuration validation failed.' }
& $caddyExe run --config $Caddyfile --adapter caddyfile
exit $LASTEXITCODE
