param([Parameter(Mandatory = $true)][string]$CoordinatorHost)

$ErrorActionPreference = 'Stop'
$hostname = $CoordinatorHost.Trim().TrimEnd('.').ToLowerInvariant()
$tcp = [Net.Sockets.TcpClient]::new()
$stream = $null
$certificate = $null
$policyErrors = [Net.Security.SslPolicyErrors]::None
try {
    $tcp.Connect($hostname, 443)
    $callback = [Net.Security.RemoteCertificateValidationCallback]{
        param($sender, $cert, $chain, $errors)
        $script:policyErrors = $errors
        $script:certificate = [Security.Cryptography.X509Certificates.X509Certificate2]::new($cert)
        return $true
    }
    $stream = [Net.Security.SslStream]::new($tcp.GetStream(), $false, $callback)
    $stream.AuthenticateAsClient($hostname)
    if ($policyErrors -ne [Net.Security.SslPolicyErrors]::None) {
        throw "Certificate validation failed: $policyErrors. Check the hostname SAN and Windows trust store."
    }
    $san = $certificate.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.17' } | Select-Object -First 1
    if (-not $san -or $san.Format($false) -notmatch "(?i)DNS Name=$([regex]::Escape($hostname))(?:\s|,|$)") {
        throw "The coordinator certificate SAN does not contain the requested DNS hostname '$hostname'."
    }
    Write-Host "TLS verified for $hostname`:443; Windows trusts the chain and the DNS SAN matches."
} finally {
    if ($stream) { $stream.Dispose() }
    if ($certificate) { $certificate.Dispose() }
    $tcp.Dispose()
}
