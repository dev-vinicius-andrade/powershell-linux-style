# Packaging

Release flow for the three install channels:

1. **irm one-liner** — nothing to build. `install.ps1` at the repo root installs from the `main` branch tarball into the per-user module path. Works the moment the repo is public.
2. **PowerShell Gallery** — run `scripts/publish-psgallery.ps1 -NuGetApiKey <key>` (key from powershellgallery.com). The `.psd1` already carries Tags/LicenseUri/ProjectUri. After publishing: `Install-Module powershell-linux-style -Scope CurrentUser`.
3. **Chocolatey** — `packaging/choco/` holds the package. Per release:
   - Tag the repo `v<version>` and bump the `.nuspec` version to match.
   - Compute checksums (`irm <tag tarball url> -OutFile t.gz; Get-FileHash t.gz`) and fill the `Checksum ''` placeholder in `tools/chocolateyInstall.ps1`.
   - `choco pack` in `packaging/choco/`, then `choco push` (community repo submission goes through chocolatey-community moderation).

**winget:** not a clean fit — winget installs executables/installers, and a PowerShell module has neither. The module path install is exactly what `install.ps1` does, so the one-liner is the winget-shaped answer. Revisit only if a shim exe is ever added.
