#Requires -Version 7.0
<#
.SYNOPSIS
    Installs the powershell-linux-style module into the current user's pwsh module path.
.DESCRIPTION
    Downloads the module from GitHub, extracts it into the per-user module path
    and prints how to verify. Works on Windows, Linux and macOS with pwsh 7+.
.EXAMPLE
    irm https://raw.githubusercontent.com/dev-vinicius-andrade/powershell-linux-style/main/install.ps1 | iex
#>
$ErrorActionPreference = 'Stop'

$repo = 'dev-vinicius-andrade/powershell-linux-style'
$name = 'powershell-linux-style'

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw "$name needs PowerShell 7+. Install pwsh from https://aka.ms/powershell"
}

$modulesRoot = if ($IsWindows) {
    Join-Path $HOME 'Documents\PowerShell\Modules'
} else {
    Join-Path $HOME '.local/share/powershell/Modules'
}

$tmp = Join-Path ([IO.Path]::GetTempPath()) "psls-install-$([GUID]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $tmp -Force | Out-Null

try {
    Write-Host 'Downloading module...' -ForegroundColor Cyan
    $tarball = Join-Path $tmp 'module.tar.gz'
    Invoke-WebRequest "https://github.com/$repo/archive/refs/heads/main.tar.gz" -OutFile $tarball
    tar -xzf $tarball -C $tmp
    $src = Join-Path $tmp "$name-main"

    $manifest = Join-Path $src "$name.psd1"
    $version = (Import-PowerShellDataFile $manifest).ModuleVersion
    $dest = Join-Path $modulesRoot (Join-Path $name $version)

    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    Copy-Item $manifest -Destination $dest -Force
    Copy-Item (Join-Path $src "$name.psm1") -Destination $dest -Force
    Copy-Item (Join-Path $src 'src') -Destination $dest -Recurse -Force

    # Wire the module into the current user's profile (CurrentUser/CurrentHost)
    # so it loads in every new session. Guarded: only append once.
    $profileLine = "if (-not (Get-Module -Name '$name')) { Import-Module '$name' -ErrorAction SilentlyContinue }"
    $profileDir = Split-Path $PROFILE -Parent
    if ($profileDir -and -not (Test-Path $profileDir)) {
        New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
    }
    $profileContent = if (Test-Path $PROFILE) { Get-Content $PROFILE -Raw -ErrorAction SilentlyContinue } else { '' }
    if ($profileContent -notmatch [regex]::Escape($profileLine)) {
        Add-Content -Path $PROFILE -Value $profileLine -Encoding utf8NoBOM
    }

    Write-Host "Installed $name $version -> $dest" -ForegroundColor Green
    Write-Host 'Open a new pwsh window and try:  ls -la'
    Write-Host "(Already imported this session? Import-Module $name -Force)"
} finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
