# powershell-linux-style profile loader.
# Dot-source from $PROFILE (CurrentUser/CurrentHost) or run directly from the
# repo. Idempotent: no-op if the module is already loaded. Produces no output.
if (Get-Module -Name 'powershell-linux-style') { return }

$moduleName = 'powershell-linux-style'

# Prefer the per-user module path used by install.ps1.
$modulesRoot = if ($IsWindows) {
    Join-Path $HOME 'Documents\PowerShell\Modules'
} else {
    Join-Path $HOME '.local/share/powershell/Modules'
}

$installedManifest = Get-ChildItem -Path (Join-Path $modulesRoot $moduleName) -Filter "$moduleName.psd1" -Recurse -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending |
    Select-Object -First 1 -ExpandProperty FullName

if ($installedManifest) {
    try { Import-Module $installedManifest -ErrorAction Stop } catch { }
    return
}

# Fall back to the repo (source) manifest when run from the checkout.
$sourceManifest = Join-Path $PSScriptRoot "$moduleName.psd1"
if (Test-Path $sourceManifest) {
    try { Import-Module $sourceManifest -ErrorAction Stop } catch { }
}
