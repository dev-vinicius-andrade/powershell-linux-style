BeforeAll {
    $moduleRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$moduleRoot/src/commands/head.ps1"
}

Describe 'head' {
    BeforeAll {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "head-tests-$(New-Guid)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null
    }

    AfterAll {
        Remove-Item -Recurse -Force $testDir -ErrorAction SilentlyContinue
    }

    It 'Outputs first 10 lines by default' {
        $file = Join-Path $testDir 'default.txt'
        1..20 | ForEach-Object { "line $_" } | Set-Content -LiteralPath $file
        $result = @(head $file)
        $result.Count | Should -Be 10
        $result[0] | Should -Be 'line 1'
        $result[9] | Should -Be 'line 10'
    }

    It '-n 5 outputs first 5 lines' {
        $file = Join-Path $testDir 'n5.txt'
        1..20 | ForEach-Object { "line $_" } | Set-Content -LiteralPath $file
        $result = @(head -n 5 $file)
        $result.Count | Should -Be 5
        $result[4] | Should -Be 'line 5'
    }

    It '-c 20 outputs approximately first 20 characters' {
        $file = Join-Path $testDir 'bytes.txt'
        'ABCDEFGHIJKLMNOPQRSTUVWXYZ' | Set-Content -LiteralPath $file -NoNewline
        $result = head -c 20 $file
        $result.Length | Should -Be 20
        $result | Should -Be 'ABCDEFGHIJKLMNOPQRST'
    }

    It 'Outputs string objects by default for pipeline compatibility' {
        $file = Join-Path $testDir 'strings.txt'
        'hello', 'world' | Set-Content -LiteralPath $file
        $result = @(head $file)
        $result[0] | Should -BeOfType [string]
    }

    It 'Accepts pipeline file path input' {
        $file = Join-Path $testDir 'pipepath.txt'
        'alpha', 'beta', 'gamma' | Set-Content -LiteralPath $file
        $result = @(Get-Item -LiteralPath $file | head -n 2)
        $result.Count | Should -Be 2
        $result[0] | Should -Be 'alpha'
    }

    It 'Accepts pipeline string content input' {
        $result = @('one', 'two', 'three' | head -n 2)
        $result.Count | Should -Be 2
        $result[0] | Should -Be 'one'
        $result[1] | Should -Be 'two'
    }

    It 'Multiple files show headers by default' {
        $f1 = Join-Path $testDir 'multi1.txt'
        $f2 = Join-Path $testDir 'multi2.txt'
        'a' | Set-Content -LiteralPath $f1
        'b' | Set-Content -LiteralPath $f2
        $result = @(head $f1 $f2)
        $result[0] | Should -Match "^==> .*multi1\.txt <==$"
        $result[1] | Should -Be 'a'
        $result[2] | Should -Match "^==> .*multi2\.txt <==$"
        $result[3] | Should -Be 'b'
    }

    It '-q suppresses headers with multiple files' {
        $f1 = Join-Path $testDir 'quiet1.txt'
        $f2 = Join-Path $testDir 'quiet2.txt'
        'x' | Set-Content -LiteralPath $f1
        'y' | Set-Content -LiteralPath $f2
        $result = @(head -q $f1 $f2)
        $result.Count | Should -Be 2
        $result[0] | Should -Be 'x'
        $result[1] | Should -Be 'y'
    }

    It '-v forces headers even with single file' {
        $file = Join-Path $testDir 'verbose.txt'
        'solo' | Set-Content -LiteralPath $file
        $result = @(head -v $file)
        $result.Count | Should -Be 2
        $result[0] | Should -Match "^==> .*verbose\.txt <==$"
        $result[1] | Should -Be 'solo'
    }

    It 'Empty file returns nothing' {
        $file = Join-Path $testDir 'empty.txt'
        New-Item -ItemType File -Path $file -Force | Out-Null
        $result = @(head $file)
        $result.Count | Should -Be 0
    }
}