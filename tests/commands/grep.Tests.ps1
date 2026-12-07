BeforeAll {
    Import-Module "$PSScriptRoot/../../powershell-linux-style.psd1" -Force
}

Describe 'grep' {
    BeforeEach {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "grep-test-$(New-Guid)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null
        Set-Content -Path "$testDir/file1.txt" -Value "hello world`nfoo bar`nHELLO again"
        Set-Content -Path "$testDir/file2.txt" -Value "no match here`njust text"
        Set-Content -Path "$testDir/file3.log" -Value "error: something broke`ninfo: all good`nerror: another issue"
    }

    AfterEach {
        Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'finds matching lines in a file' {
        $result = @(grep "hello" "$testDir/file1.txt")
        $result.Count | Should -Be 1
    }

    It 'is case-sensitive by default' {
        $result = @(grep "HELLO" "$testDir/file1.txt")
        $result.Count | Should -Be 1
        $result = @(grep "hello" "$testDir/file1.txt")
        $result.Count | Should -Be 1
    }

    It 'matches case-insensitively with -i' {
        $result = @(grep -i "hello" "$testDir/file1.txt")
        $result.Count | Should -Be 2
    }

    It 'searches recursively with -r' {
        $result = @(grep -r "error" $testDir)
        $result.Count | Should -Be 2
    }

    It 'lists only filenames with -l' {
        $result = @(grep -r -l "error" $testDir)
        $result.Count | Should -Be 1
        $result[0] | Should -Match 'file3\.log$'
    }

    It 'counts matches with -c' {
        $result = grep -c "error" "$testDir/file3.log"
        $result | Should -Be 2
    }

    It 'inverts match with -v' {
        $result = @(grep -v "error" "$testDir/file3.log")
        $result.Count | Should -Be 1
        $result[0] | Should -Match 'all good'
    }

    It 'accepts pipeline string input' {
        $result = @(@("hello world", "foo bar", "hello again") | grep "hello")
        $result.Count | Should -Be 2
    }

    It 'outputs match objects by default for pipeline compatibility' {
        $result = grep "hello" "$testDir/file1.txt"
        $result.PSObject.Properties.Name | Should -Contain 'LineNumber'
    }

    It 'returns nothing when no match found' {
        $result = @(grep "nonexistent" "$testDir/file1.txt")
        $result.Count | Should -Be 0
    }

    It 'caps results with -m (MaxCount)' {
        Set-Content -Path "$testDir/many.txt" -Value "a1`na2`na3`na4`na5"
        $result = @(grep -m 3 "a" "$testDir/many.txt")
        $result.Count | Should -Be 3
    }

    It 'caps piped results with -m' {
        $result = @('a','a','a','a' | grep -m 2 "a")
        $result.Count | Should -Be 2
    }

    It 'survives multi-stage pipelines (grep | Measure-Object)' {
        $count = ('a1','b2','a3' | grep -i "a" | Measure-Object).Count
        $count | Should -Be 2
    }
}