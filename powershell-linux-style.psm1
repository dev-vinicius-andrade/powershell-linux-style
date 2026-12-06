# Dot-source helpers first (commands may depend on them)
Get-ChildItem -Path "$PSScriptRoot/src/helpers/*.ps1" -ErrorAction SilentlyContinue |
    ForEach-Object { . $_.FullName }

# Dot-source each command file
Get-ChildItem -Path "$PSScriptRoot/src/commands/*.ps1" -ErrorAction SilentlyContinue |
    ForEach-Object { . $_.FullName }