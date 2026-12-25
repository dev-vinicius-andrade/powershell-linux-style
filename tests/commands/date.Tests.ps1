BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/date.ps1"
}

Describe 'date' {
    It 'Default output matches GNU-style format' {
        $output = date
        $output | Should -BeOfType [string]
        $output | Should -Match '^\w{3} \w{3} \s?\d{1,2} \d{2}:\d{2}:\d{2} \S+ \d{4}$'
    }

    It 'Output is a string' {
        $output = date
        $output.GetType().Name | Should -Be 'String'
    }

    It '-d parses a date string' {
        $output = date -d '2026-01-01 12:00:00' '+%Y-%m-%d %H:%M:%S'
        $output | Should -Be '2026-01-01 12:00:00'
    }

    It '-d with default format shows parsed date' {
        $output = date -d '2026-01-01 12:00:00'
        $output | Should -Match '^Thu Jan 1 12:00:00 \S+ 2026$'
    }

    It '-u prints UTC' {
        $output = date -u
        $output | Should -Match ' UTC \d{4}$'
    }

    It '-u with -d converts to UTC' {
        $output = date -u -d '2026-01-01 12:00:00' '+%Y-%m-%d %H:%M:%S %Z'
        # Local offset may shift hour; zone must be UTC and date parseable.
        $output | Should -Match '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} UTC$'
    }

    It '-I prints ISO 8601 format' {
        $output = date -I -d '2026-01-01 12:00:00'
        $output | Should -Match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}[+-]\d{2}:\d{2}$'
    }

    It '-R prints RFC 2822 format' {
        $output = date -R -d '2026-01-01 12:00:00'
        $output | Should -Match '^\w{3}, \d{2} \w{3} \d{4} \d{2}:\d{2}:\d{2} [+-]\d{4}$'
    }

    It 'Custom format +%Y-%m-%d' {
        $output = date -d '2026-01-01 12:00:00' '+%Y-%m-%d'
        $output | Should -Be '2026-01-01'
    }

    It 'Custom format +%H:%M:%S' {
        $output = date -d '2026-01-01 12:34:56' '+%H:%M:%S'
        $output | Should -Be '12:34:56'
    }

    It 'Custom format maps %A %B %e %T %F %s %z' {
        $output = date -d '2026-01-01 12:00:00' '+%A %B %e %T %F %s %z'
        $output | Should -Match '^Thursday January \s?1 12:00:00 2026-01-01 \d+ [+-]\d{4}$'
    }

    It 'Unknown % codes pass through literally' {
        $output = date -d '2026-01-01 12:00:00' '+%Y %Q %%'
        $output | Should -Be '2026 %Q %'
    }

    It '-r prints file modification time' {
        $tmp = Join-Path $TestDrive 'date-test.txt'
        Set-Content -LiteralPath $tmp -Value 'x'
        (Get-Item -LiteralPath $tmp).LastWriteTime = [DateTime]::new(2026, 1, 1, 12, 0, 0)
        $output = date -r $tmp '+%Y-%m-%d %H:%M:%S'
        $output | Should -Be '2026-01-01 12:00:00'
    }

    It '-r with missing file errors' {
        $output = date -r 'no-such-file-xyz-123' 2>&1
        $output | Should -Not -BeNullOrEmpty
    }

    It 'Invalid -d errors' {
        $output = date -d 'not-a-date-xyz' 2>&1
        $output | Should -Not -BeNullOrEmpty
        $output | Should -Match 'invalid date'
    }

    It '-s warns' {
        $output = @(date -s '2026-01-01 12:00:00' 3>&1)
        ($output -join ' ') | Should -Match 'Set-Date'
    }

    It 'Accepts pipeline input as date string' {
        $output = '2026-01-01 12:00:00' | date '+%Y-%m-%d %H:%M:%S'
        $output | Should -Be '2026-01-01 12:00:00'
    }

    It 'Pipeline input with default format shows parsed date' {
        $output = '2026-01-01 12:00:00' | date
        $output | Should -Match '^Thu Jan 1 12:00:00 \S+ 2026$'
    }
}
