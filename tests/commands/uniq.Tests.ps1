BeforeAll {
    . "$PSScriptRoot/../../src/commands/uniq.ps1"
}

Describe 'uniq' {
    It 'Removes adjacent duplicate lines' {
        $input = @('a', 'a', 'b', 'b', 'c')
        $result = $input | uniq
        $result | Should -Be @('a', 'b', 'c')
    }

    It 'Does NOT remove non-adjacent duplicates' {
        $input = @('a', 'b', 'a')
        $result = $input | uniq
        $result | Should -Be @('a', 'b', 'a')
    }

    It '-c prefixes lines with occurrence count' {
        $input = @('a', 'a', 'a', 'b', 'c', 'c')
        $result = $input | uniq -c
        $result.Count | Should -Be 3
        $result[0] | Should -Match '^\s*3\s+a$'
        $result[1] | Should -Match '^\s*1\s+b$'
        $result[2] | Should -Match '^\s*2\s+c$'
    }

    It '-d shows only repeated (duplicate) lines' {
        $input = @('a', 'a', 'b', 'c', 'c', 'c')
        $result = $input | uniq -d
        $result | Should -Be @('a', 'c')
    }

    It '-u shows only unique (non-repeated) lines' {
        $input = @('a', 'a', 'b', 'c', 'c', 'd')
        $result = $input | uniq -u
        $result | Should -Be @('b', 'd')
    }

    It '-i performs case-insensitive comparison' {
        $input = @('Hello', 'hello', 'HELLO', 'World')
        $result = $input | uniq -i
        $result | Should -Be @('Hello', 'World')
    }

    It 'Accepts pipeline string input' {
        $result = "line1`nline1`nline2" | uniq
        $result | Should -Be @('line1', 'line2')
    }

    It 'Accepts file path input' {
        $tempFile = [System.IO.Path]::GetTempFileName()
        try {
            Set-Content -Path $tempFile -Value @('x', 'x', 'y', 'z', 'z')
            $result = uniq $tempFile
            $result | Should -Be @('x', 'y', 'z')
        } finally {
            Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue
        }
    }

    It 'Returns nothing for empty input' {
        $result = @() | uniq
        $result | Should -BeNullOrEmpty
    }

    It 'Passes single line through unchanged' {
        $result = 'only-one' | uniq
        $result | Should -Be 'only-one'
    }

    It '-i with -c counts case-insensitively' {
        $input = @('Foo', 'foo', 'FOO', 'Bar')
        $result = $input | uniq -i -c
        $result.Count | Should -Be 2
        $result[0] | Should -Match '^\s*3\s+Foo$'
        $result[1] | Should -Match '^\s*1\s+Bar$'
    }

    It '-d with -i finds case-insensitive duplicates' {
        $input = @('A', 'a', 'B', 'C', 'c')
        $result = $input | uniq -d -i
        $result | Should -Be @('A', 'C')
    }
}