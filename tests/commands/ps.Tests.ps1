BeforeAll {
    . "$PSScriptRoot/../../src/commands/ps.ps1"
}

Describe 'ps' {
    BeforeEach {
        $script:fakeProcs = @(
            [PSCustomObject]@{
                Id           = 1234
                ProcessName  = 'fake-one'
                CPU          = 1.5
                StartTime    = (Get-Date).AddMinutes(-10)
                WorkingSet64 = 1048576
            }
            [PSCustomObject]@{
                Id           = 5678
                ProcessName   = 'fake-two'
                CPU          = 0.5
                StartTime    = (Get-Date).AddMinutes(-5)
                WorkingSet64 = 2097152
            }
        )
        Mock Get-Process {
            if ($Id) {
                return @($script:fakeProcs | Where-Object { $Id -contains $_.Id })
            }
            return $script:fakeProcs
        }
    }

    It 'lists processes by default' {
        $result = @(ps)
        $result.Count | Should -Be 2
    }

    It 'outputs objects by default for pipeline compatibility' {
        $result = ps
        $result[0] | Should -Not -BeOfType [string]
        $result[0].PSObject.Properties.Name | Should -Contain 'Id'
        $result[0].PSObject.Properties.Name | Should -Contain 'ProcessName'
    }

    It 'filters by PID with -p' {
        $result = @(ps -p 1234)
        $result.Count | Should -Be 1
        $result[0].Id | Should -Be 1234
    }

    It 'accepts multiple PIDs with -p' {
        $result = @(ps -p 1234, 5678)
        $result.Count | Should -Be 2
    }

    It 'returns nothing for a nonexistent PID' {
        $result = @(ps -p 9999)
        $result.Count | Should -Be 0
    }

    It 'lists all processes with -a' {
        $result = @(ps -a)
        $result.Count | Should -Be 2
    }

    It 'lists all processes with -e' {
        $result = @(ps -e)
        $result.Count | Should -Be 2
    }

    It 'prints full-format text with -f' {
        $result = @(ps -f -p 1234)
        $result.Count | Should -Be 2
        $result[0] | Should -Match 'PID'
        $result[0] | Should -Match 'PPID'
        $result[0] | Should -Match 'CMD'
        $result[0] | Should -Match 'STAT'
        $result[0] | Should -Match '%CPU'
        $result[0] | Should -Match '%MEM'
        $result[0] | Should -Match 'TIME'
        $result[0] | Should -Match 'COMMAND'
        $result[1] | Should -Match '^\s*1234\s+\d+\s+fake-one'
    }

    It 'prints only the header with -f for a nonexistent PID' {
        $result = @(ps -f -p 9999)
        $result.Count | Should -Be 1
        $result[0] | Should -Match 'PID'
    }

    It 'accepts PIDs from the pipeline' {
        $result = @(1234 | ps)
        $result.Count | Should -Be 1
        $result[0].Id | Should -Be 1234
    }

    It 'accepts process objects from the pipeline' {
        $result = @($script:fakeProcs[1] | ps)
        $result.Count | Should -Be 1
        $result[0].Id | Should -Be 5678
    }

    It 'prints custom format with -o' {
        $result = @(ps -o pid,ppid,cmd,%cpu,%mem -p 1234)
        $result.Count | Should -Be 2
        $result[0] | Should -Match 'pid'
        $result[0] | Should -Match 'ppid'
        $result[0] | Should -Match 'cmd'
        $result[1] | Should -Match '^\s*1234\s+0\s+fake-one'
    }

    It 'prints ? for unknown -o fields' {
        $result = @(ps -o pid,foobar -p 1234)
        $result[1] | Should -Match '\?'
    }
}

Describe 'ps (real processes)' {
    It 'includes the current process with -u' {
        $result = @(ps -u)
        $result.Id | Should -Contain $PID
    }

    It 'includes the current process by default' {
        $result = @(ps)
        $result.Id | Should -Contain $PID
    }

    It 'returns nothing for a nonexistent PID' {
        $result = @(ps -p 2147483647)
        $result.Count | Should -Be 0
    }
}
