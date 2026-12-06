param(
    [Parameter(Mandatory = $true)][string]$Path,
    [Parameter(Mandatory = $true)][ValidateSet('true', 'false')][string]$Mode
)

$ErrorActionPreference = 'Stop'
$target = [IO.Path]::GetFullPath($Path)
$lines = if (Test-Path -LiteralPath $target) { @(Get-Content -LiteralPath $target) } else { @() }
$preserved = @($lines | Where-Object { $_ -notmatch '^\s*EDUGUARD_DEMO_MODE\s*=' })
$preserved += "EDUGUARD_DEMO_MODE=$Mode"
$temporary = "$target.tmp"
[IO.File]::WriteAllLines($temporary, $preserved, [Text.UTF8Encoding]::new($false))
Move-Item -LiteralPath $temporary -Destination $target -Force
