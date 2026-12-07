$ErrorActionPreference = 'Stop'

$name = 'powershell-linux-style'
$version = $env:ChocolateyPackageVersion
$toolsDir = Split-Path -Parent $MyInvocation.MyCommand.Definition

# Release flow: tag the repo as v<version> first; the nuspec version must match the tag.
# For chocolatey-community moderation, fill both checksums from the tagged tarball:
#   irm $url -OutFile module.tar.gz ; Get-FileHash module.tar.gz -Algorithm SHA256
$url = "https://github.com/dev-vinicius-andrade/powershell-linux-style/archive/refs/tags/v$version.tar.gz"

Install-ChocolateyZipPackage -PackageName $name `
  -Url $url `
  -UnzipLocation $toolsDir `
  -Checksum '' `
  -ChecksumType 'sha256'

$src = Join-Path $toolsDir "$name-$version"
$manifest = Join-Path $src "$name.psd1"
if (-not (Test-Path $manifest)) { throw "Tag v$version not found or archive layout changed; expected $manifest" }

$modulesRoot = if ($IsWindows) {
  Join-Path $env:USERPROFILE 'Documents\PowerShell\Modules'
} else {
  Join-Path $HOME '.local/share/powershell/Modules'
}
$dest = Join-Path $modulesRoot (Join-Path $name $version)
New-Item -ItemType Directory -Path $dest -Force | Out-Null

Copy-Item @($manifest, (Join-Path $src "$name.psm1")) -Destination $dest -Force
Copy-Item (Join-Path $src 'src') -Destination $dest -Recurse -Force

Write-Host "Installed $name $version into $dest"
Write-Host 'Open a new pwsh window and try: ls -la'
