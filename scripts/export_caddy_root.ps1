param([string]$Destination = (Join-Path $env:TEMP 'EduGuard-Caddy-Root.crt'))

$ErrorActionPreference = 'Stop'
$root = Join-Path $env:APPDATA 'Caddy\pki\authorities\local\root.crt'
if (-not (Test-Path -LiteralPath $root)) {
    throw "Caddy root certificate was not found at the current user's Caddy data path: $root"
}
$destinationPath = [IO.Path]::GetFullPath($Destination)
Copy-Item -LiteralPath $root -Destination $destinationPath -Force
$cert = [Security.Cryptography.X509Certificates.X509Certificate2]::new($destinationPath)
try {
    $fingerprint = [BitConverter]::ToString($cert.GetCertHash([Security.Cryptography.HashAlgorithmName]::SHA256)).Replace('-', '')
    Write-Host "Copied the public CA root certificate to $destinationPath"
    Write-Host "Verify this SHA-256 fingerprint with the client through a separate trusted channel: $fingerprint"
    Write-Host 'Do not copy the root private key or any Caddy data-directory private-key files.'
} finally { $cert.Dispose() }
