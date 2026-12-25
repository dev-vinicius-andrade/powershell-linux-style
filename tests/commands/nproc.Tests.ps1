BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/nproc.ps1"
}

Describe 'nproc' {
    It 'Prints a positive integer' {
        $output = nproc
        $output | Should -Match '^\d+$'
        [int]$output | Should -BeGreaterThan 0
    }

    It 'Matches [Environment]::ProcessorCount' {
        nproc | Should -Be ([string][System.Environment]::ProcessorCount)
    }

    It '--all returns the same value as the default' {
        nproc --all | Should -Be (nproc)
        nproc --all | Should -Be ([string][System.Environment]::ProcessorCount)
    }

    It 'Accepts pipeline input and prints the count once' {
        $output = @('ignored', 'also ignored' | nproc)
        $output.Count | Should -Be 1
        $output[0] | Should -Be ([string][System.Environment]::ProcessorCount)
    }

    It 'Output is a numeric string' {
        $output = nproc
        $output | Should -BeOfType [string]
        $output | Should -Match '^\d+$'
    }

    It '--ignore warns that it is unsupported on Windows' {
        $null = nproc --ignore 0 -WarningVariable capturedWarnings -WarningAction SilentlyContinue
        $capturedWarnings | Should -Not -BeNullOrEmpty
        ($capturedWarnings | Out-String) | Should -Match 'not supported on Windows'
    }

    It '--ignore still prints the ProcessorCount value' {
        nproc --ignore 0,1 -WarningAction SilentlyContinue |
            Should -Be ([string][System.Environment]::ProcessorCount)
    }
}
