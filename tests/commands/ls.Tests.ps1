BeforeAll {
    Import-Module "$PSScriptRoot/../../powershell-linux-style.psd1" -Force
}

Describe 'ls' {
    BeforeEach {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "ls-test-$(New-Guid)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null
        New-Item -ItemType File -Path "$testDir/file1.txt" -Force | Out-Null
        New-Item -ItemType File -Path "$testDir/file2.txt" -Force | Out-Null
        New-Item -ItemType File -Path "$testDir/.hidden" -Force | Out-Null
        New-Item -ItemType Directory -Path "$testDir/subdir" -Force | Out-Null
    }

    AfterEach {
        Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'lists files in a directory' {
        $result = @(ls $testDir)
        $result.Count | Should -Be 3 # file1, file2, subdir (not .hidden)
    }

    It 'shows hidden files with -a' {
        $result = @(ls -a $testDir)
        $result.Count | Should -Be 4 # includes .hidden
    }

    It 'outputs objects by default for pipeline compatibility' {
        $result = ls $testDir
        $result[0].PSObject.Properties.Name | Should -Contain 'Name'
    }

    It 'formats long output with -l' {
        $result = @(ls -l $testDir)
        $result[0] | Should -Match '^[\-d]rwx'
    }

    It 'accepts pipeline input' {
        $result = @($testDir | ls)
        $result.Count | Should -Be 3
    }

    It 'sorts by name by default' {
        $result = @(ls $testDir)
        $result[0].Name | Should -Be 'file1.txt'
        $result[1].Name | Should -Be 'file2.txt'
    }

    It 'reverses sort with -rev' {
        $result = @(ls -rev $testDir)
        $result[0].Name | Should -Be 'subdir'
    }
}