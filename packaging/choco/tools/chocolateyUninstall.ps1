$ErrorActionPreference = 'Stop'

$name = 'powershell-linux-style'
$version = $env:ChocolateyPackageVersion

$modulesRoot = if ($IsWindows) {
  Join-Path $env:USERPROFILE 'Documents\PowerShell\Modules'
} else {
  Join-Path $HOME '.local/share/powershell/Modules'
}
$dest = Join-Path $modulesRoot $name

if (Test-Path $dest) {
  Remove-Item $dest -Recurse -Force
  Write-Host "Removed $dest"
}
