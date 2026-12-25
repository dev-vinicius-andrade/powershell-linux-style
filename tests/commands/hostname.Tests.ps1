BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/hostname.ps1"
}

Describe 'hostname' {
    It 'Prints the host name by default' {
        $output = hostname
        $output | Should -Not -BeNullOrEmpty
    }

    It 'Matches $env:COMPUTERNAME or [Environment]::MachineName' {
        $output = hostname
        $expected = @([System.Environment]::MachineName, $env:COMPUTERNAME) |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
            Select-Object -First 1
        $output | Should -Be $expected
    }

    It '-s returns the short name' {
        $short = hostname -s
        $expected = [System.Environment]::MachineName
        $short | Should -Be $expected
        $short | Should -Not -Match '\.'
    }

    It '-f returns the fully qualified domain name' {
        $fqdn = hostname -f
        $fqdn | Should -Not -BeNullOrEmpty
        $short = hostname -s
        $fqdn | Should -Match "^$([regex]::Escape($short))(\..*)?$"
    }

    It '-d returns the domain name or empty' {
        $domain = hostname -d
        $fqdn = hostname -f
        if ($fqdn -match '\.') {
            $expected = ($fqdn -split '\.', 2)[1]
            $domain | Should -Be $expected
            $domain | Should -Not -BeNullOrEmpty
        } else {
            $domain | Should -Be ''
        }
    }

    It '-F reads the host name from a file' {
        $file = Join-Path $TestDrive 'hostname.txt'
        Set-Content -LiteralPath $file -Value 'myhost.example.com' -NoNewline
        hostname -F $file | Should -Be 'myhost.example.com'
    }

    It '-F missing file errors' {
        $missing = Join-Path $TestDrive 'no-such-hostname-file.txt'
        { hostname -F $missing -ErrorAction Stop } | Should -Throw
    }

    It 'Output is a string' {
        hostname | Should -BeOfType [string]
        hostname -f | Should -BeOfType [string]
        hostname -s | Should -BeOfType [string]
    }

    It 'Accepts pipeline input and still prints the host name' {
        $expected = [System.Environment]::MachineName
        $output = 'ignored' | hostname
        $output | Should -Be $expected
    }
}
