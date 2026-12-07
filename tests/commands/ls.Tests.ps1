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
        # Real permission bits: mode char, then 9 perm chars (r, w, x or -)
        $result[0] | Should -Match '^[\-d][r\-][w\-][x\-][r\-][w\-][x\-][r\-][w\-][x\-]'
    }

    It 'shows long output with real owner, not blanks' {
        $result = @(ls -l $testDir)
        ($result[0] -split '\s+')[2] | Should -Not -Be ''
    }

    It 'sorts by size descending with -S (largest first)' {
        Set-Content "$testDir/big.txt" ('x' * 500)
        Set-Content "$testDir/small.txt" 'x'
        # Files only: directories carry no Length property and sort last
        $result = @(ls -S $testDir | Where-Object { -not $_.PSIsContainer })
        $result[0].Name | Should -Be 'big.txt'
        $result[1].Name | Should -Be 'small.txt' # 1 byte, ahead of the 0-byte files
    }

    It 'sorts by time descending with -t (newest first)' {
        Set-Content "$testDir/older.txt" 'a'
        Start-Sleep -Milliseconds 50
        Set-Content "$testDir/newer.txt" 'b'
        $result = @(ls -t $testDir)
        ($result | Select-Object -First 1).Name | Should -Be 'newer.txt'
    }

    It 'accepts GNU bundled short flags (-la)' {
        $result = @(ls -la $testDir)
        $result.Count | Should -Be 4 # includes .hidden
        $result[0] | Should -Match '^[\-d]' # long format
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