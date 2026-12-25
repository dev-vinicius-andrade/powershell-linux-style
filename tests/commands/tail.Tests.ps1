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

    It 'Empty file returns nothing' {
        $result = @(tail $emptyFile)
        $result.Count | Should -Be 0
    }

    Describe 'tail -f (follow mode)' {
        BeforeEach {
            $followFile = Join-Path $testDir "follow-$(New-Guid).txt"
            @('seed-1', 'seed-2', 'seed-3') | Set-Content -Path $followFile
        }

        AfterEach {
            Remove-Item -Path $followFile -Force -ErrorAction SilentlyContinue
        }

        It '-f -n 1 -FollowSeconds prints last line then appended lines' {
            $appendJob = Start-ThreadJob -ScriptBlock {
                param($path)
                Start-Sleep -Milliseconds 600
                Add-Content -Path $path -Value 'appended-a'
                Add-Content -Path $path -Value 'appended-b'
            } -ArgumentList $followFile
            try {
                $result = @(tail -f -n 1 -FollowSeconds 1.5 $followFile)
            } finally {
                Wait-Job $appendJob -Timeout 10 | Out-Null
                Remove-Job $appendJob -Force
            }
            $result[0] | Should -Be 'seed-3'
            $result | Should -Contain 'appended-a'
            $result | Should -Contain 'appended-b'
        }

        It '-f -n 0 -FollowSeconds prints only appended lines' {
            $appendJob = Start-ThreadJob -ScriptBlock {
                param($path)
                Start-Sleep -Milliseconds 600
                Add-Content -Path $path -Value 'new-line-1'
            } -ArgumentList $followFile
            try {
                $result = @(tail -f -n 0 -FollowSeconds 1.5 $followFile)
            } finally {
                Wait-Job $appendJob -Timeout 10 | Out-Null
                Remove-Job $appendJob -Force
            }
            $result | Should -Not -Contain 'seed-1'
            $result | Should -Not -Contain 'seed-2'
            $result | Should -Not -Contain 'seed-3'
            $result | Should -Contain 'new-line-1'
        }

        It '-f captures lines from two separate appends' {
            $appendJob = Start-ThreadJob -ScriptBlock {
                param($path)
                Start-Sleep -Milliseconds 500
                Add-Content -Path $path -Value 'wave-1'
                Start-Sleep -Milliseconds 600
                Add-Content -Path $path -Value 'wave-2'
            } -ArgumentList $followFile
            try {
                $result = @(tail -f -n 0 -FollowSeconds 2.5 $followFile)
            } finally {
                Wait-Job $appendJob -Timeout 10 | Out-Null
                Remove-Job $appendJob -Force
            }
            $result | Should -Contain 'wave-1'
            $result | Should -Contain 'wave-2'
        }

        It '-f resets and prints from start after truncation' {
            $appendJob = Start-ThreadJob -ScriptBlock {
                param($path)
                Start-Sleep -Milliseconds 500
                Set-Content -Path $path -Value @('trunc-a', 'trunc-b')
            } -ArgumentList $followFile
            try {
                $result = @(tail -f -n 0 -FollowSeconds 1.5 $followFile)
            } finally {
                Wait-Job $appendJob -Timeout 10 | Out-Null
                Remove-Job $appendJob -Force
            }
            $result | Should -Contain 'trunc-a'
            $result | Should -Contain 'trunc-b'
            $result | Should -Not -Contain 'seed-1'
        }

        It '-f prints initial last-N lines then keeps following' {
            $result = @(tail -f -n 2 -FollowSeconds 0.3 $followFile)
            $result.Count | Should -Be 2
            $result[0] | Should -Be 'seed-2'
            $result[1] | Should -Be 'seed-3'
        }

        It '-f with 2 paths errors clearly' {
            $second = Join-Path $testDir "follow2-$(New-Guid).txt"
            'x' | Set-Content -Path $second
            try {
                $result = @(tail -f -FollowSeconds 0.3 $followFile $second 2>&1)
                $errors = $result | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }
                $errors.Count | Should -BeGreaterOrEqual 1
                ($errors[0].ToString()) | Should -Match 'exactly one'
            } finally {
                Remove-Item -Path $second -Force -ErrorAction SilentlyContinue
            }
        }

        It '-f with nonexistent path errors clearly' {
            $missing = Join-Path $testDir 'does-not-exist.txt'
            $result = @(tail -f -FollowSeconds 0.3 $missing 2>&1)
            $errors = $result | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }
            $errors.Count | Should -BeGreaterOrEqual 1
            ($errors[0].ToString()) | Should -Match 'No such file'
        }
    }
}