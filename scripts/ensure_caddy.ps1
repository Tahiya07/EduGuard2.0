param([Parameter(Mandatory = $true)][string]$OutputDirectory)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$version = '2.11.9'
$asset = "caddy_${version}_windows_amd64.zip"
$checksumsHash = 'e4e1e43b78299733b19b8aeab8abebcf57aef4f5dae617be125016f9e4e0299f'
$release = "https://github.com/caddyserver/caddy/releases/download/v$version"
$out = [IO.Path]::GetFullPath($OutputDirectory)
$stage = Join-Path $out "stage-$([guid]::NewGuid().ToString('N'))"
$zip = Join-Path $stage $asset
$checksums = Join-Path $stage "caddy_${version}_checksums.txt"
New-Item -ItemType Directory -Path $stage -Force | Out-Null
function Get-FileDigest([string]$Path, [string]$Algorithm) {
    $hasher = [Security.Cryptography.HashAlgorithm]::Create($Algorithm)
    $stream = [IO.File]::OpenRead($Path)
    try { return ([BitConverter]::ToString($hasher.ComputeHash($stream))).Replace('-', '').ToLowerInvariant() }
    finally { $stream.Dispose(); $hasher.Dispose() }
}
try {
    Invoke-WebRequest -Uri "$release/caddy_${version}_checksums.txt" -OutFile $checksums
    $actualChecksumsHash = Get-FileDigest $checksums 'SHA256'
    if ($actualChecksumsHash -ne $checksumsHash) { throw 'The official Caddy checksum manifest did not match its pinned SHA-256.' }
    $line = Get-Content -LiteralPath $checksums | Where-Object { $_ -match "\s$([regex]::Escape($asset))\s*$" } | Select-Object -First 1
    if (-not $line) { throw 'The pinned Caddy Windows archive was not listed in the official checksum manifest.' }
    $expectedArchiveHash = ($line.Trim() -split '\s+')[0].ToLowerInvariant()
    Invoke-WebRequest -Uri "$release/$asset" -OutFile $zip
    $actualArchiveHash = Get-FileDigest $zip 'SHA512'
    if ($actualArchiveHash -ne $expectedArchiveHash) { throw 'The Caddy archive SHA-512 check failed.' }
    Expand-Archive -LiteralPath $zip -DestinationPath $stage -Force
    $caddyExe = Join-Path $stage 'caddy.exe'
    if (-not (Test-Path -LiteralPath $caddyExe)) { throw 'The verified Caddy archive did not contain caddy.exe.' }
    New-Item -ItemType Directory -Path $out -Force | Out-Null
    Copy-Item -LiteralPath $caddyExe -Destination (Join-Path $out 'caddy.exe') -Force
    Invoke-WebRequest -Uri "https://raw.githubusercontent.com/caddyserver/caddy/v$version/LICENSE" `
        -OutFile (Join-Path $out 'CADDY-LICENSE.txt')
    $versionOutput = & (Join-Path $out 'caddy.exe') version 2>&1
    if ($LASTEXITCODE -ne 0 -or $versionOutput -notmatch [regex]::Escape($version)) {
        throw 'The packaged Caddy binary did not report the pinned version.'
    }
    Write-Host "Verified and staged Caddy $version for Windows x64."
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
}
