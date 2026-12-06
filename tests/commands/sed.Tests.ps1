BeforeAll {
    $moduleRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$moduleRoot/src/commands/sed.ps1"
}

Describe 'sed' {
    It 's/foo/bar/ substitutes first occurrence only' {
        $result = "foo foo foo" | sed 's/foo/bar/'
        $result | Should -Be 'bar foo foo'
    }

    It 's/foo/bar/g substitutes all occurrences' {
        $result = "foo foo foo" | sed 's/foo/bar/g'
        $result | Should -Be 'bar bar bar'
    }

    It '/pattern/d deletes matching lines' {
        $input = @("keep", "delete me", "keep too")
        $result = $input | sed '/delete/d'
        $result | Should -Be @("keep", "keep too")
    }

    It '-n with /pattern/p prints only matching lines' {
        $input = @("alpha", "beta", "gamma")
        $result = $input | sed -n '/beta/p'
        $result | Should -Be 'beta'
    }

    It 'accepts pipeline string input' {
        $result = "hello world" | sed 's/world/universe/'
        $result | Should -Be 'hello universe'
    }

    It 'accepts pipeline file path input via Get-Item' {
        $tempFile = [System.IO.Path]::GetTempFileName()
        try {
            Set-Content -Path $tempFile -Value "line one`nline two`nline three"
            $result = Get-Item $tempFile | sed 's/two/TWO/'
            $result | Should -Contain 'line TWO'
        } finally {
            Remove-Item $tempFile -Force -ErrorAction SilentlyContinue
        }
    }

    It 'case-insensitive substitution with i flag' {
        $result = "Hello HELLO hello" | sed 's/hello/hi/gi'
        $result | Should -Be 'hi hi hi'
    }

    It 'expression via -e flag works' {
        $result = "aaa bbb" | sed -e 's/aaa/xxx/'
        $result | Should -Be 'xxx bbb'
    }

    It 'expression as positional arg works' {
        $result = "test line" | sed 's/test/pass/'
        $result | Should -Be 'pass line'
    }

    It 'empty input returns nothing' {
        $result = "" | sed 's/foo/bar/'
        # Empty string through pipeline produces one empty line; sed processes it
        # but since there is no match, it outputs the empty line unchanged.
        # However, if truly no input is piped, result should be null/empty.
        $result2 = @() | sed 's/foo/bar/'
        $result2 | Should -BeNullOrEmpty
    }

    It 'multiple -e expressions are applied in order' {
        $result = "abc def" | sed -e @('s/abc/ABC/', 's/def/DEF/')
        $result | Should -Be 'ABC DEF'
    }

    It 'line number address targets specific line' {
        $input = @("first", "second", "third")
        $result = $input | sed '2s/second/SECOND/'
        $result | Should -Be @("first", "SECOND", "third")
    }

    It '-i flag emits warning and does not crash' {
        $warnings = @()
        $result = "test" | sed -i 's/test/pass/' -WarningVariable warnings
        $warnings.Count | Should -BeGreaterThan 0
        $warnings[0] | Should -Match 'not yet supported'
        $result | Should -Be 'pass'
    }
}