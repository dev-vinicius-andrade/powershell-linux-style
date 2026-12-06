BeforeAll {
    Import-Module "$PSScriptRoot/../../powershell-linux-style.psd1" -Force
}

Describe 'awk' {
    BeforeEach {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "awk-test-$(New-Guid)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null
        Set-Content -Path "$testDir/data.txt" -Value "one two three`nfour five six`nseven eight nine"
        Set-Content -Path "$testDir/csv.txt" -Value "a,b,c`nd,e,f`ng,h,i"
        Set-Content -Path "$testDir/log.txt" -Value "info: started`nerror: failed`ninfo: done"
    }

    AfterEach {
        Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It '{ print $1 } prints first field' {
        $result = @("one two three" | awk '{ print $1 }')
        $result.Count | Should -Be 1
        $result[0] | Should -Be 'one'
    }

    It '{ print $2 } prints second field' {
        $result = @("one two three" | awk '{ print $2 }')
        $result.Count | Should -Be 1
        $result[0] | Should -Be 'two'
    }

    It '-F , changes field separator to comma' {
        $result = @("a,b,c" | awk -F ',' '{ print $2 }')
        $result.Count | Should -Be 1
        $result[0] | Should -Be 'b'
    }

    It '{ print $1, $3 } prints multiple fields' {
        $result = @("one two three" | awk '{ print $1, $3 }')
        $result.Count | Should -Be 1
        $result[0] | Should -Be 'one three'
    }

    It '/pattern/ filters matching lines' {
        $result = @(awk '/error/ { print $0 }' "$testDir/log.txt")
        $result.Count | Should -Be 1
        $result[0] | Should -Match 'error'
    }

    It 'accepts pipeline string input' {
        $input = @("alpha beta", "gamma delta", "epsilon zeta")
        $result = @($input | awk '{ print $1 }')
        $result.Count | Should -Be 3
        $result[0] | Should -Be 'alpha'
        $result[1] | Should -Be 'gamma'
        $result[2] | Should -Be 'epsilon'
    }

    It 'accepts file path input' {
        $result = @(awk '{ print $2 }' "$testDir/data.txt")
        $result.Count | Should -Be 3
        $result[0] | Should -Be 'two'
        $result[1] | Should -Be 'five'
        $result[2] | Should -Be 'eight'
    }

    It 'default separator splits on whitespace' {
        $result = @("  one   two   three  " | awk '{ print $2 }')
        $result.Count | Should -Be 1
        $result[0] | Should -Be 'two'
    }

    It 'NR variable gives line number' {
        $result = @(awk '{ print NR }' "$testDir/data.txt")
        $result.Count | Should -Be 3
        $result[0] | Should -Be '1'
        $result[1] | Should -Be '2'
        $result[2] | Should -Be '3'
    }

    It 'empty input returns nothing' {
        $result = @("" | awk '{ print $1 }')
        # Empty string split produces one empty element; filter it
        $nonEmpty = @($result | Where-Object { $_ -ne '' })
        $nonEmpty.Count | Should -Be 0
    }

    It 'NF variable gives number of fields' {
        $result = @("one two three" | awk '{ print NF }')
        $result.Count | Should -Be 1
        $result[0] | Should -Be '3'
    }

    It '{ print $0 } prints entire line' {
        $result = @("hello world" | awk '{ print $0 }')
        $result.Count | Should -Be 1
        $result[0] | Should -Be 'hello world'
    }
}