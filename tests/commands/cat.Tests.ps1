BeforeAll {
    $moduleRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$moduleRoot/src/commands/cat.ps1"
}

Describe 'cat' {
    BeforeAll {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "cat-tests-$(Get-Random)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null

        # Create test files
        $singleFile = Join-Path $testDir 'single.txt'
        Set-Content -LiteralPath $singleFile -Value @('line one', 'line two', 'line three') -NoNewline:$false

        $blankFile = Join-Path $testDir 'blanks.txt'
        Set-Content -LiteralPath $blankFile -Value "first`n`n`nsecond`n`nthird" -NoNewline:$false

        $multiFile1 = Join-Path $testDir 'multi1.txt'
        Set-Content -LiteralPath $multiFile1 -Value 'aaa' -NoNewline:$false

        $multiFile2 = Join-Path $testDir 'multi2.txt'
        Set-Content -LiteralPath $multiFile2 -Value 'bbb' -NoNewline:$false

        $tabFile = Join-Path $testDir 'tabs.txt'
        [System.IO.File]::WriteAllText($tabFile, "col1`tcol2`n")
    }

    AfterAll {
        Remove-Item -LiteralPath $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'Reads and outputs file content by default' {
        $result = @(cat $singleFile)
        $result.Count | Should -Be 3
        $result[0] | Should -Be 'line one'
        $result[1] | Should -Be 'line two'
        $result[2] | Should -Be 'line three'
    }

    It 'Outputs string objects by default for pipeline compatibility' {
        $result = @(cat $singleFile)
        $result[0] | Should -BeOfType [string]
    }

    It '-n numbers all lines' {
        $result = @(cat -n $singleFile)
        $result.Count | Should -Be 3
        $result[0] | Should -Match '^\s+1\t'
        $result[1] | Should -Match '^\s+2\t'
        $result[2] | Should -Match '^\s+3\t'
    }

    It '-b numbers only non-blank lines' {
        $result = @(cat -b $blankFile)
        # first, (blank), (blank), second, (blank), third
        # Non-blank lines get numbers: 1, 2, 3
        $numberedLines = @($result | Where-Object { $_ -match '^\s+\d+\t' })
        $numberedLines.Count | Should -Be 3
        $numberedLines[0] | Should -Match '^\s+1\t'
        $numberedLines[1] | Should -Match '^\s+2\t'
        $numberedLines[2] | Should -Match '^\s+3\t'
    }

    It '-s squeezes consecutive blank lines' {
        $result = @(cat -s $blankFile)
        # Original: first, blank, blank, second, blank, third (6 lines)
        # Squeezed: first, blank, second, blank, third (5 lines)
        $result.Count | Should -Be 5
    }

    It '-E appends $ to line ends' {
        $result = @(cat -E $singleFile)
        $result[0] | Should -Be 'line one$'
        $result[1] | Should -Be 'line two$'
        $result[2] | Should -Be 'line three$'
    }

    It 'Accepts pipeline file path input' {
        $fileInfo = Get-Item -LiteralPath $singleFile
        $result = @($fileInfo | cat)
        $result.Count | Should -Be 3
        $result[0] | Should -Be 'line one'
    }

    It 'Accepts pipeline string content input' {
        $result = @("hello`nworld" | cat)
        $result.Count | Should -Be 2
        $result[0] | Should -Be 'hello'
        $result[1] | Should -Be 'world'
    }

    It 'Concatenates multiple files' {
        $result = @(cat $multiFile1 $multiFile2)
        $result.Count | Should -Be 2
        $result[0] | Should -Be 'aaa'
        $result[1] | Should -Be 'bbb'
    }

    It 'Produces no output for nonexistent file' {
        $result = @(cat '/nonexistent/path/file.txt' -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It '-T displays tabs as ^I' {
        $result = @(cat -T $tabFile)
        $result[0] | Should -BeLike '*^I*'
    }

    It '-ShowAll is equivalent to -ShowNonprinting -ShowEnds -ShowTabs' {
        $resultA = @(cat -ShowAll $tabFile)
        $resultVET = @(cat -ShowNonprinting -ShowEnds -ShowTabs $tabFile)
        $resultA | Should -Be $resultVET
    }
}