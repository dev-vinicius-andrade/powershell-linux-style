BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/df.ps1"
}

Describe 'df' {
    It 'Lists mounted drives by default' {
        $output = @(df)
        $output.Count | Should -BeGreaterThan 0
    }

    It 'Output has Filesystem, Size, Used, Avail, UsePercent and MountedOn properties' {
        $output = @(df)
        $output.Count | Should -BeGreaterThan 0
        foreach ($row in $output) {
            $row.PSObject.Properties.Name | Should -Contain 'Filesystem'
            $row.PSObject.Properties.Name | Should -Contain 'Size'
            $row.PSObject.Properties.Name | Should -Contain 'Used'
            $row.PSObject.Properties.Name | Should -Contain 'Avail'
            $row.PSObject.Properties.Name | Should -Contain 'UsePercent'
            $row.PSObject.Properties.Name | Should -Contain 'MountedOn'
            $row.Filesystem | Should -Not -BeNullOrEmpty
            $row.MountedOn | Should -Not -BeNullOrEmpty
        }
    }

    It 'Outputs objects, not strings' {
        $output = @(df)
        $output[0] | Should -Not -BeOfType [string]
        $output[0].GetType().Name | Should -Be 'PSCustomObject'
    }

    It 'Default sizes are raw byte counts (numeric)' {
        $output = @(df)
        foreach ($row in $output) {
            $row.Size | Should -BeOfType [long]
            $row.Used | Should -BeOfType [long]
            $row.Avail | Should -BeOfType [long]
        }
    }

    It '-h formats sizes human-readable' {
        $output = @(df -h)
        $output.Count | Should -BeGreaterThan 0
        foreach ($row in $output) {
            $row.Size | Should -BeOfType [string]
            $row.Size | Should -Match '^\d+(\.\d+)?[KMGT]$|^\d+$'
            $row.Used | Should -BeOfType [string]
            $row.Avail | Should -BeOfType [string]
        }
    }

    It '-T includes filesystem type' {
        $output = @(df -T)
        $output.Count | Should -BeGreaterThan 0
        foreach ($row in $output) {
            $row.PSObject.Properties.Name | Should -Contain 'Type'
            $row.Type | Should -Not -BeNullOrEmpty
        }
    }

    It 'Without -T, no Type property' {
        $output = @(df)
        foreach ($row in $output) {
            $row.PSObject.Properties.Name | Should -Not -Contain 'Type'
        }
    }

    It '-t filters by filesystem type' {
        $all = @(df -T)
        $all.Count | Should -BeGreaterThan 0
        $type = $all[0].Type
        $filtered = @(df -t $type -T)
        $filtered.Count | Should -BeGreaterThan 0
        foreach ($row in $filtered) {
            $row.Type | Should -Be $type
        }
    }

    It '-t with unmatched type returns nothing' {
        $output = @(df -t 'no-such-fstype-xyz')
        $output.Count | Should -Be 0
    }

    It 'Positional path filters to containing drive' {
        $output = @(df '/')
        $output.Count | Should -Be 1
        $output[0].MountedOn | Should -Be '/'
    }

    It 'Positional path returns a single row with positive Size' {
        $output = @(df '/')
        $output.Count | Should -Be 1
        $output[0].Size | Should -BeGreaterThan 0
        $output[0].UsePercent | Should -BeGreaterOrEqual 0
    }

    It 'Positional path under a mount filters to that mount' {
        $output = @(df '/tmp')
        $output.Count | Should -BeGreaterThan 0
        foreach ($row in $output) {
            '/tmp'.StartsWith($row.MountedOn, [System.StringComparison]::Ordinal) | Should -BeTrue
        }
    }

    It 'No-match positional returns nothing' {
        # A bare name matching no drive name or root prefix. (An absolute
        # path under '/' always matches the '/' drive, as in GNU df.)
        $output = @(df 'no-such-drive-xyz' 2>$null)
        $output.Count | Should -Be 0
    }

    It 'UsePercent is between 0 and 100' {
        $output = @(df)
        foreach ($row in $output) {
            $row.UsePercent | Should -BeGreaterOrEqual 0
            $row.UsePercent | Should -BeLessOrEqual 100
        }
    }

    It 'Size is greater than 0 for real drives' {
        $output = @(df)
        foreach ($row in $output) {
            $row.Size | Should -BeGreaterThan 0
        }
    }

    It '-a includes at least as many drives as default' {
        $defaultCount = @(df).Count
        $allCount = @(df -a).Count
        $allCount | Should -BeGreaterOrEqual $defaultCount
    }

    It 'Accepts pipeline input' {
        $output = @('/' | df)
        $output.Count | Should -Be 1
        $output[0].MountedOn | Should -Be '/'
    }

    It 'Piped input with -h returns human-readable sizes' {
        $output = @('/' | df -h)
        $output.Count | Should -Be 1
        $output[0].Size | Should -BeOfType [string]
        $output[0].Size | Should -Match '^\d+(\.\d+)?[KMGT]$|^\d+$'
    }
}
