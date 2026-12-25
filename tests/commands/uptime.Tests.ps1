BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/uptime.ps1"
}

Describe 'uptime' {
    It 'prints uptime as a positive whole number of seconds' {
        $output = uptime
        $output | Should -Not -BeNullOrEmpty
        $output | Should -Match '^\d+$'
        [long]$output | Should -BeGreaterThan 0
    }

    It 'matches /proc/uptime on Linux' {
        if (-not $IsLinux -or -not (Test-Path -LiteralPath '/proc/uptime')) { Set-ItResult -Skipped; return }
        $before = [double]((Get-Content -LiteralPath '/proc/uptime' -TotalCount 1 | Select-Object -First 1) -split '\s+')[0]
        $output = uptime
        $after = [double]((Get-Content -LiteralPath '/proc/uptime' -TotalCount 1 | Select-Object -First 1) -split '\s+')[0]
        $value = [long]$output
        $value | Should -BeGreaterOrEqual ($before - 5)
        $value | Should -BeLessOrEqual ($after + 5)
    }

    It '-p prints pretty format starting with "up "' {
        $output = uptime -p
        $output | Should -Match '^up \d+ (day|days|hour|hours|minute|minutes)'
        $output | Should -Not -Match '^up \d+$'
    }

    It '-p uses word units, not compact suffixes' {
        $output = uptime -p
        $output | Should -Not -Match '\d+[dhms]\b'
        $output | Should -Match 'day|hour|minute'
    }

    It '-s prints an ISO 8601 timestamp' {
        $output = uptime -s
        $output | Should -Match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}[+-]\d{2}:\d{2}$'
        { [DateTimeOffset]::Parse($output, [System.Globalization.CultureInfo]::InvariantCulture) } | Should -Not -Throw
    }

    It '-s timestamp is in the past and close to now minus uptime' {
        $before = Get-Date
        $output = uptime -s
        $after = Get-Date
        $parsed = [DateTimeOffset]::Parse($output, [System.Globalization.CultureInfo]::InvariantCulture)
        $parsed.LocalDateTime | Should -BeLessOrEqual $after
        $parsed.LocalDateTime | Should -BeGreaterOrEqual $before.AddDays(-365)
        $uptimeSeconds = [long](uptime)
        $elapsed = ($after - $parsed.LocalDateTime).TotalSeconds
        [Math]::Abs($elapsed - $uptimeSeconds) | Should -BeLessThan 120
    }

    It '-h prints a human-readable duration without the "up " prefix' {
        $output = uptime -h
        $output | Should -Not -Match '^up '
        $output | Should -Match '^\d+ (day|days|hour|hours|minute|minutes|second|seconds)(, \d+ (day|days|hour|hours|minute|minutes|second|seconds))*$'
    }

    It 'accepts pipeline input and still prints uptime once' {
        $output = @('ignored' | uptime)
        $output.Count | Should -Be 1
        $output[0] | Should -Match '^\d+$'
    }

    It 'accepts pipeline input with -p' {
        $output = @('ignored' | uptime -p)
        $output.Count | Should -Be 1
        $output[0] | Should -Match '^up '
    }

    It 'output is a string for all modes' {
        uptime | Should -BeOfType [string]
        uptime -p | Should -BeOfType [string]
        uptime -s | Should -BeOfType [string]
        uptime -h | Should -BeOfType [string]
    }

    It '-s takes precedence over -p and -h' {
        $output = uptime -p -s
        $output | Should -Match '^\d{4}-\d{2}-\d{2}T'
        $output = uptime -h -s
        $output | Should -Match '^\d{4}-\d{2}-\d{2}T'
    }
}
