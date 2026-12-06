param()

$ErrorActionPreference = 'Stop'
$key = Read-Host 'Enter a coordinator invitation key (12–256 characters)' -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($key)
try {
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    if ($plain.Length -lt 12 -or $plain.Length -gt 256) {
        throw 'The invitation key must contain 12 to 256 characters.'
    }
    # Keep this secret out of the package, .env file, command history, and logs.
    # Windows stores per-user environment values in the current user's profile;
    # other processes running as that same user can still read them.
    [Environment]::SetEnvironmentVariable('FL_REGISTRATION_KEY', $plain, 'User')
    $env:FL_REGISTRATION_KEY = $plain
    $packageRoot = Split-Path -Parent $PSScriptRoot
    $launcher = Join-Path $packageRoot 'EduGuard.exe'
    if (Test-Path -LiteralPath $launcher) {
        Write-Host 'Coordinator invitation key configured. Starting EduGuard without displaying or saving the key in the package.'
        Start-Process -FilePath $launcher
    } else {
        Write-Host 'Coordinator invitation key configured for this Windows user. Start EduGuard from this user account.'
    }
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
    $plain = $null
    $key = $null
}
