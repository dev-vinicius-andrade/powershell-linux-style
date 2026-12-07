<#
.SYNOPSIS
    Publishes the module to the PowerShell Gallery (owner only).
.DESCRIPTION
    Requires a NuGet API key from powershellgallery.com (account settings -> API keys).
.EXAMPLE
    ./scripts/publish-psgallery.ps1 -NuGetApiKey <your-key>
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$NuGetApiKey,

    [string]$Path = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)

if (Get-Command Publish-PSResource -ErrorAction SilentlyContinue) {
    Publish-PSResource -Path $Path -Repository PSGallery -ApiKey $NuGetApiKey
} else {
    Publish-Module -Path $Path -NuGetApiKey $NuGetApiKey
}

Write-Host 'Published. Verify at https://www.powershellgallery.com/packages/powershell-linux-style'
