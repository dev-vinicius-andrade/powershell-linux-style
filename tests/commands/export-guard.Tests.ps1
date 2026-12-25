BeforeAll {
    $script:RepoRoot = Resolve-Path (Join-Path $PSScriptRoot '../..')
    $script:ManifestPath = Join-Path $script:RepoRoot 'powershell-linux-style.psd1'
    $script:CommandFiles = @(
        Get-ChildItem -Path (Join-Path $script:RepoRoot 'src/commands/*.ps1') -File |
            ForEach-Object { $_.BaseName }
    )
    $script:ExportedFunctions = @(
        (Import-PowerShellDataFile -Path $script:ManifestPath).FunctionsToExport
    )
}

Describe 'FunctionsToExport drift guard' {
    It 'lists every src/commands/*.ps1 file in FunctionsToExport' {
        $missing = @($script:CommandFiles | Where-Object { $_ -notin $script:ExportedFunctions })
        $missing | Should -BeNullOrEmpty -Because "every command file must be exported (missing: $($missing -join ', '))"
    }

    It 'lists only files present in src/commands/' {
        $extra = @($script:ExportedFunctions | Where-Object { $_ -notin $script:CommandFiles })
        $extra | Should -BeNullOrEmpty -Because "every FunctionsToExport entry must have a command file (extra: $($extra -join ', '))"
    }

    It 'has no duplicate entries in FunctionsToExport' {
        $duplicates = @(
            $script:ExportedFunctions |
                Group-Object |
                Where-Object { $_.Count -gt 1 } |
                ForEach-Object { $_.Name }
        )
        $duplicates | Should -BeNullOrEmpty -Because "FunctionsToExport must not repeat entries (duplicates: $($duplicates -join ', '))"
    }

    It 'exports every command file as a function after import' {
        Import-Module $script:ManifestPath -Force
        $missing = @(
            $script:CommandFiles | Where-Object {
                -not (Get-Command -Name $_ -CommandType Function -ErrorAction SilentlyContinue)
            }
        )
        $missing | Should -BeNullOrEmpty -Because "every command file must define an exported function (missing: $($missing -join ', '))"
    }
}
