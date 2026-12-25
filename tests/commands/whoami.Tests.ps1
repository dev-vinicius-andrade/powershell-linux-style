BeforeAll {
    $commandPath = Join-Path $PSScriptRoot '../../src/commands/whoami.ps1'
    . $commandPath

    # Expected username, resolved the same way the brief specifies:
    # $env:USERNAME on Windows, $env:USER elsewhere, with the same
    # fallbacks the implementation uses when those are unset.
    $script:ExpectedUser = $null
    if ($IsWindows) {
        $script:ExpectedUser = $env:USERNAME
        if (-not $script:ExpectedUser) {
            try { $script:ExpectedUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name } catch { }
        }
        if (-not $script:ExpectedUser) { $script:ExpectedUser = [System.Environment]::UserName }
        if ($script:ExpectedUser -and $script:ExpectedUser.Contains('\')) {
            $script:ExpectedUser = $script:ExpectedUser.Substring($script:ExpectedUser.LastIndexOf('\') + 1)
        }
        if ($script:ExpectedUser -and $script:ExpectedUser.Contains('@')) {
            $script:ExpectedUser = $script:ExpectedUser.Substring(0, $script:ExpectedUser.IndexOf('@'))
        }
    } else {
        $script:ExpectedUser = $env:USER
        if (-not $script:ExpectedUser) { $script:ExpectedUser = [System.Environment]::UserName }
    }
}

Describe 'whoami' {
    Context 'Default behavior' {
        It 'Prints a non-empty username' {
            $result = whoami
            $result | Should -Not -BeNullOrEmpty
        }

        It 'Matches $env:USERNAME or $env:USER' {
            $result = whoami
            $result | Should -Be $script:ExpectedUser
        }

        It 'Output is a string' {
            $result = whoami
            $result | Should -BeOfType [string]
        }

        It 'Returns a single result' {
            $result = @(whoami)
            $result.Count | Should -Be 1
        }

        It 'Has no domain prefix in default output' {
            $result = whoami
            $result | Should -Not -Match '\\'
            $result | Should -Not -Match '^[^\\]+\\'
            if ($IsWindows) {
                try {
                    $fullName = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
                    if ($fullName -and $fullName.Contains('\')) {
                        $result | Should -Not -Be $fullName
                    }
                } catch { }
            }
        }
    }

    Context '-s flag' {
        It '-s returns a SID string starting with S-' {
            $result = whoami -s
            $result | Should -Not -BeNullOrEmpty
            $result | Should -Match '^S-'
        }

        It '-s output is a string' {
            $result = whoami -s
            $result | Should -BeOfType [string]
        }

        It '-s returns a single result' {
            $result = @(whoami -s)
            $result.Count | Should -Be 1
        }
    }

    Context '-u flag' {
        It '-u returns a numeric UID on Linux/macOS' {
            if ($IsWindows) {
                Set-ItResult -Skipped -Because '-u is numeric only on Linux/macOS; Windows returns the SID value'
                return
            }
            $result = whoami -u
            $result | Should -Not -BeNullOrEmpty
            $result | Should -Match '^\d+$'
        }

        It '-u returns the SID value on Windows' {
            if (-not $IsWindows) {
                Set-ItResult -Skipped -Because 'Windows-only branch'
                return
            }
            $result = whoami -u
            $result | Should -Match '^S-'
        }

        It '-u matches $env:UID when $env:UID is set' {
            if ($IsWindows -or -not ($env:UID -match '^\d+$')) {
                Set-ItResult -Skipped -Because '$env:UID not set on this platform'
                return
            }
            $result = whoami -u
            $result | Should -Be $env:UID
        }

        It '-u output is a string' {
            $result = whoami -u
            $result | Should -BeOfType [string]
        }
    }

    Context 'Pipeline input' {
        It 'Accepts pipeline input and still prints the username' {
            $result = 'ignored' | whoami
            $result | Should -Be $script:ExpectedUser
        }

        It 'Pipeline input produces a single result' {
            $result = @('ignored' | whoami)
            $result.Count | Should -Be 1
        }

        It 'Pipeline input with -s returns a SID' {
            $result = 'ignored' | whoami -s
            $result | Should -Match '^S-'
        }
    }
}
