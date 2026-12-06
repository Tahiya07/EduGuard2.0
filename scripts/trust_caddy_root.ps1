param(
    [Parameter(Mandatory = $true)][string]$CertificatePath,
    [Parameter(Mandatory = $true)][string]$ExpectedSha256
)

$ErrorActionPreference = 'Stop'
$cert = [Security.Cryptography.X509Certificates.X509Certificate2]::new([IO.Path]::GetFullPath($CertificatePath))
try {
    $actual = [BitConverter]::ToString($cert.GetCertHash([Security.Cryptography.HashAlgorithmName]::SHA256)).Replace('-', '')
    $expected = ($ExpectedSha256 -replace '[^0-9A-Fa-f]', '').ToUpperInvariant()
    if ($actual -ne $expected) { throw 'The root certificate fingerprint does not match the separately verified fingerprint.' }
    Write-Host "Certificate: $($cert.Subject)"
    Write-Host "SHA-256 fingerprint: $actual"
    $answer = Read-Host 'Type TRUST only after checking this fingerprint with the coordinator operator in person or by another trusted channel'
    if ($answer -cne 'TRUST') { throw 'Certificate trust installation cancelled.' }
    Import-Certificate -FilePath ([IO.Path]::GetFullPath($CertificatePath)) -CertStoreLocation 'Cert:\CurrentUser\Root' | Out-Null
    Write-Host 'Root certificate added to this Windows user trust store.'
} finally { $cert.Dispose() }
