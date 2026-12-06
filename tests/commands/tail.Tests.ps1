BeforeAll {
    $moduleRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$moduleRoot/src/commands/tail.ps1"
}

Describe 'tail' {
    BeforeAll {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "tail-tests-$(New-Guid)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null

        # Create a 20-line test file
        $lines1to20 = 1..20 | ForEach-Object { "line $_" }
        $testFile1 = Join-Path $testDir 'file1.txt'
        $lines1to20 | Set-Content -Path $testFile1

        # Create a second test file
        $linesAtoE = @('alpha', 'beta', 'gamma', 'delta', 'epsilon')
        $testFile2 = Join-Path $testDir 'file2.txt'
        $linesAtoE | Set-Content -Path $testFile2

        # Create an empty file
        $emptyFile = Join-Path $testDir 'empty.txt'
        New-Item -ItemType File -Path $emptyFile -Force | Out-Null
    }

    AfterAll {
        Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'Outputs last 10 lines by default' {
        $result = @(tail $testFile1)
        $result.Count | Should -Be 10
        $result[0] | Should -Be 'line 11'
        $result[-1] | Should -Be 'line 20'
    }

    It '-n 5 outputs last 5 lines' {
        $result = @(tail -n 5 $testFile1)
        $result.Count | Should -Be 5
        $result[0] | Should -Be 'line 16'
        $result[-1] | Should -Be 'line 20'
    }

    It '-c 20 outputs approximately last 20 characters' {
        $result = tail -c 20 $testFile1
        $result.Length | Should -BeLessOrEqual 20
        $result | Should -Match 'line 20'
    }

    It 'Outputs string objects by default for pipeline compatibility' {
        $result = tail -n 3 $testFile1
        $result | Should -BeOfType [string]
    }

    It 'Accepts pipeline file path input' {
        $result = @(Get-Item $testFile1 | tail -n 3)
        $result.Count | Should -Be 3
        $result[-1] | Should -Be 'line 20'
    }

    It 'Accepts pipeline string content input' {
        $inputLines = @('one', 'two', 'three', 'four', 'five')
        $result = @($inputLines | tail -n 2)
        $result.Count | Should -Be 2
        $result[0] | Should -Be 'four'
        $result[1] | Should -Be 'five'
    }

    It 'Multiple files produce headers' {
        $result = @(tail $testFile1 $testFile2)
        $headers = $result | Where-Object { $_ -match '^==> .* <==$' }
        $headers.Count | Should -Be 2
        $headers[0] | Should -Match 'file1\.txt'
        $headers[1] | Should -Match 'file2\.txt'
    }

    It '-q suppresses headers with multiple files' {
        $result = @(tail -q $testFile1 $testFile2)
        $headers = $result | Where-Object { $_ -match '^==> .* <==$' }
        $headers.Count | Should -Be 0
    }

    It '-v forces headers with single file' {
        $result = @(tail -v $testFile1)
        $headers = @($result | Where-Object { $_ -match '^==> .* <==$' })
        $headers.Count | Should -Be 1
        $headers[0] | Should -Match 'file1\.txt'
    }

    It '-f emits a warning and still outputs last-N result' {
        $result = @(tail -f -n 3 $testFile1 3>&1)
        $warnings = $result | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }
        $warnings.Count | Should -BeGreaterOrEqual 1
        $warnings[0].Message | Should -Match 'follow mode'
        $outputLines = $result | Where-Object { $_ -is [string] }
        $outputLines.Count | Should -Be 3
    }

    It 'Empty file returns nothing' {
        $result = @(tail $emptyFile)
        $result.Count | Should -Be 0
    }
}