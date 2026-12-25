BeforeAll {
    $moduleRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$moduleRoot/src/commands/input.ps1"
}

Describe 'input' {
    BeforeAll {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "input-tests-$(Get-Random)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null

        $singleFile = Join-Path $testDir 'single.txt'
        Set-Content -LiteralPath $singleFile -Value @('line one', 'line two', 'line three') -NoNewline:$false

        $multiFile1 = Join-Path $testDir 'multi1.txt'
        Set-Content -LiteralPath $multiFile1 -Value @('aaa', 'bbb') -NoNewline:$false

        $multiFile2 = Join-Path $testDir 'multi2.txt'
        Set-Content -LiteralPath $multiFile2 -Value @('ccc', 'ddd') -NoNewline:$false

        $emptyFile = Join-Path $testDir 'empty.txt'
        Set-Content -LiteralPath $emptyFile -Value '' -NoNewline

        $missingFile = Join-Path $testDir 'missing.txt'
    }

    AfterAll {
        Remove-Item -LiteralPath $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'Reads and outputs file lines as strings' {
        $result = @(input $singleFile)
        $result.Count | Should -Be 3
        $result[0] | Should -Be 'line one'
        $result[1] | Should -Be 'line two'
        $result[2] | Should -Be 'line three'
        $result[0] | Should -BeOfType [string]
    }

    It 'Reads multiple files in order' {
        $result = @(input $multiFile1 $multiFile2)
        $result.Count | Should -Be 4
        $result[0] | Should -Be 'aaa'
        $result[1] | Should -Be 'bbb'
        $result[2] | Should -Be 'ccc'
        $result[3] | Should -Be 'ddd'
    }

    It '-n numbers lines like cat -n' {
        $result = @(input -n $singleFile)
        $result.Count | Should -Be 3
        $result[0] | Should -Match '^\s+1\tline one$'
        $result[1] | Should -Match '^\s+2\tline two$'
        $result[2] | Should -Match '^\s+3\tline three$'
    }

    It '-n numbering continues across multiple files' {
        $result = @(input -n $multiFile1 $multiFile2)
        $result.Count | Should -Be 4
        $result[2] | Should -Match '^\s+3\tccc$'
        $result[3] | Should -Match '^\s+4\tddd$'
    }

    It '-r outputs the whole file as one string' {
        $result = @(input -r $singleFile)
        $result.Count | Should -Be 1
        $result[0] | Should -BeLike 'line one*line two*line three*'
    }

    It '-r outputs one string per file for multiple files' {
        $result = @(input -r $multiFile1 $multiFile2)
        $result.Count | Should -Be 2
        $result[0] | Should -BeLike 'aaa*bbb*'
        $result[1] | Should -BeLike 'ccc*ddd*'
    }

    It '-e appends $ to show line endings like cat -E' {
        $result = @(input -e $singleFile)
        $result.Count | Should -Be 3
        $result[0] | Should -Be 'line one$'
        $result[1] | Should -Be 'line two$'
        $result[2] | Should -Be 'line three$'
    }

    It '-n and -e combine' {
        $result = @(input -n -e $singleFile)
        $result[0] | Should -Match '^\s+1\tline one\$$'
    }

    It 'Writes an error for a missing file and continues with remaining files' {
        $result = @(input $missingFile $multiFile1 2>&1)
        # Error record plus the two lines from multiFile1
        $lines = @($result | Where-Object { $_ -is [string] })
        $lines.Count | Should -Be 2
        $lines[0] | Should -Be 'aaa'
        $lines[1] | Should -Be 'bbb'
        $errors = @($result | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
        $errors.Count | Should -Be 1
        $errors[0].Exception.Message | Should -Match 'No such file or directory'
    }

    It 'Ignores pipeline input and outputs the file once' {
        $result = @('ignored one', 'ignored two' | input $singleFile)
        $result.Count | Should -Be 3
        $result[0] | Should -Be 'line one'
        $result[2] | Should -Be 'line three'
    }

    It 'Produces no output for an empty file' {
        $result = @(input $emptyFile)
        $result.Count | Should -Be 0
    }

    It 'Produces no output when no file is given' {
        $result = @(input)
        $result.Count | Should -Be 0
    }
}
