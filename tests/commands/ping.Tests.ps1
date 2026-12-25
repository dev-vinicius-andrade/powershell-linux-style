BeforeAll {
    . "$PSScriptRoot/../../src/commands/ping.ps1"
}

Describe 'ping' {
    BeforeEach {
        Mock Test-Connection {
            param($TargetName, $Count, $Delay, $BufferSize)
            $items = @()
            for ($i = 0; $i -lt $Count; $i++) {
                $items += [PSCustomObject]@{
                    Status       = 'Success'
                    Address      = '127.0.0.1'
                    BufferSize   = $BufferSize
                    ResponseTime = 1
                }
            }
            return $items
        }
    }

    It 'Pings localhost' {
        $output = @(ping localhost -c 1)
        $text = $output -join "`n"
        $text | Should -Match 'PING localhost'
        $text | Should -Match 'Reply from'
        Should -Invoke Test-Connection -Times 1 -Exactly -ParameterFilter { $TargetName -eq 'localhost' }
    }

    It '-c 1 sends one ping' {
        $output = @(ping localhost -c 1)
        $replies = @($output | Where-Object { $_ -match '^Reply from' })
        $replies.Count | Should -Be 1
        Should -Invoke Test-Connection -Times 1 -Exactly -ParameterFilter { $Count -eq 1 }
    }

    It '-c 2 sends two pings' {
        $output = @(ping localhost -c 2)
        $replies = @($output | Where-Object { $_ -match '^Reply from' })
        $replies.Count | Should -Be 2
        Should -Invoke Test-Connection -Times 1 -Exactly -ParameterFilter { $Count -eq 2 }
    }

    It 'Output contains PING header' {
        $output = @(ping localhost -c 1)
        $text = $output -join "`n"
        $text | Should -Match 'PING localhost'
    }

    It 'Output contains statistics' {
        $output = @(ping localhost -c 1)
        $text = $output -join "`n"
        $text | Should -Match 'ping statistics'
        $text | Should -Match 'packets transmitted'
        $text | Should -Match 'received'
    }

    It 'Nonexistent host produces error and no crash' {
        Mock Test-Connection { return @() }
        { ping nonexistent.invalid -c 1 -ErrorAction SilentlyContinue } | Should -Not -Throw
        $global:LASTEXITCODE | Should -Be 1
    }

    It '-s sets buffer size' {
        $output = @(ping localhost -c 1 -s 64)
        Should -Invoke Test-Connection -Times 1 -Exactly -ParameterFilter { $BufferSize -eq 64 }
        ($output -join "`n") | Should -Match 'bytes=64'
    }

    It '-t warns and still pings' {
        $output = @(ping localhost -c 1 -t -WarningVariable wv)
        $wv | Should -Not -BeNullOrEmpty
        ($wv | Out-String) | Should -Match 'continuous'
        Should -Invoke Test-Connection -Times 1 -Exactly -ParameterFilter { $Count -eq 1 }
        $output -join "`n" | Should -Match 'PING localhost'
    }

    It 'Pipeline input of host names works' {
        $output = @('localhost', 'example.com' | ping -c 1)
        $text = $output -join "`n"
        $text | Should -Match 'PING localhost'
        $text | Should -Match 'PING example\.com'
        Should -Invoke Test-Connection -Times 2 -Exactly
    }

    It 'Returns success indicator (LASTEXITCODE 0 on success)' {
        $null = @(ping localhost -c 1)
        $global:LASTEXITCODE | Should -Be 0
    }

    It '-i sets delay' {
        $null = @(ping localhost -c 1 -i 2)
        Should -Invoke Test-Connection -Times 1 -Exactly -ParameterFilter { $Delay -eq 2 }
    }

    It 'Defaults to 4 pings' {
        $null = @(ping localhost)
        Should -Invoke Test-Connection -Times 1 -Exactly -ParameterFilter { $Count -eq 4 }
    }
}
