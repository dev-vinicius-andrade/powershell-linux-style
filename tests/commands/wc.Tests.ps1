BeforeAll {
    $moduleRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$moduleRoot/src/commands/wc.ps1"
}

Describe 'wc' {
    BeforeAll {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "wc-tests-$(Get-Random)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null

        # Create test files
        $singleFile = Join-Path $testDir 'single.txt'
        [System.IO.File]::WriteAllText($singleFile, "line one`nline two`nline three`n")

        $emptyFile = Join-Path $testDir 'empty.txt'
        [System.IO.File]::WriteAllText($emptyFile, '')

        $multiFile1 = Join-Path $testDir 'multi1.txt'
        [System.IO.File]::WriteAllText($multiFile1, "aaa bbb`n")

        $multiFile2 = Join-Path $testDir 'multi2.txt'
        [System.IO.File]::WriteAllText($multiFile2, "ccc`n")

        $wordsFile = Join-Path $testDir 'words.txt'
        [System.IO.File]::WriteAllText($wordsFile, "hello world foo bar`n")
    }

    AfterAll {
        Remove-Item -LiteralPath $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'Default output shows lines, words, chars and filename' {
        $result = wc $singleFile
        $result | Should -Match '^\s+\d+\s+\d+\s+\d+\s+'
        $result | Should -Match 'single\.txt'
    }

    It '-l counts lines only' {
        $result = wc -l $singleFile
        # Should contain a number and filename, but only one count column
        $result | Should -Match '^\s+3\s+.+single\.txt'
    }

    It '-w counts words only' {
        $result = wc -w $wordsFile
        $result | Should -Match '^\s+4\s+.+words\.txt'
    }

    It '-c counts bytes/chars' {
        $result = wc -c $singleFile
        # single.txt has "line one\nline two\nline three\n" = 29 chars
        $result | Should -Match '^\s+\d+\s+.+single\.txt'
    }

    It '-m counts characters' {
        $result = wc -m $singleFile
        $result | Should -Match '^\s+\d+\s+.+single\.txt'
    }

    It 'Accepts pipeline string input' {
        $result = "hello world" | wc -w
        $result | Should -Match '2'
    }

    It 'Accepts pipeline file path input' {
        $fileInfo = Get-Item -LiteralPath $singleFile
        $result = $fileInfo | wc -l
        $result | Should -Match '^\s+3\s+.+single\.txt'
    }

    It 'Handles multiple files with total line' {
        $result = @(wc $multiFile1 $multiFile2)
        # Should have 3 lines: multi1, multi2, total
        $result.Count | Should -Be 3
        $result[-1] | Should -Match 'total'
    }

    It 'Empty file returns zeros' {
        $result = wc $emptyFile
        # Empty file has 0 lines (newlines), 0 words, 0 chars
        $result | Should -Match '^\s+0\s+0\s+0\s+.+empty\.txt'
    }

    It 'Nonexistent file produces no output' {
        $result = @(wc '/nonexistent/path/file.txt' -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It 'Pipeline string default shows all counts' {
        $result = "one two three" | wc
        # Should have three numbers
        $parts = ($result.Trim() -split '\s+')
        $parts.Count | Should -BeGreaterOrEqual 3
    }
}