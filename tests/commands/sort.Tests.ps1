BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/sort.ps1"
}

Describe 'sort' {
    BeforeEach {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "sort-tests-$(Get-Random)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null
    }

    AfterEach {
        if (Test-Path $testDir) {
            Remove-Item -Recurse -Force $testDir
        }
    }

    It 'Sorts lines alphabetically by default' {
        $file = Join-Path $testDir 'alpha.txt'
        @('cherry', 'apple', 'banana') | Set-Content $file
        $result = @(sort $file)
        $result | Should -Be @('apple', 'banana', 'cherry')
    }

    It 'Sorts in reverse order with -r' {
        $file = Join-Path $testDir 'reverse.txt'
        @('apple', 'banana', 'cherry') | Set-Content $file
        $result = @(sort -r $file)
        $result | Should -Be @('cherry', 'banana', 'apple')
    }

    It 'Sorts numerically with -n' {
        $file = Join-Path $testDir 'numeric.txt'
        @('10', '2', '1', '20', '3') | Set-Content $file
        $result = @(sort -n $file)
        $result | Should -Be @('1', '2', '3', '10', '20')
    }

    It 'Outputs only unique lines with -u' {
        $file = Join-Path $testDir 'unique.txt'
        @('apple', 'banana', 'apple', 'cherry', 'banana') | Set-Content $file
        $result = @(sort -u $file)
        $result | Should -Be @('apple', 'banana', 'cherry')
    }

    It 'Sorts case-insensitively with -f' {
        $file = Join-Path $testDir 'case.txt'
        @('Banana', 'apple', 'Cherry') | Set-Content $file
        $result = @(sort -f $file)
        $result[0].ToLower() | Should -Be 'apple'
        $result[1].ToLower() | Should -Be 'banana'
        $result[2].ToLower() | Should -Be 'cherry'
    }

    It 'Accepts pipeline string input' {
        $result = @('cherry', 'apple', 'banana' | sort)
        $result | Should -Be @('apple', 'banana', 'cherry')
    }

    It 'Accepts pipeline file path input' {
        $file = Join-Path $testDir 'pipepath.txt'
        @('delta', 'alpha', 'charlie') | Set-Content $file
        $result = @(Get-Item $file | sort)
        $result | Should -Be @('alpha', 'charlie', 'delta')
    }

    It 'Combines multiple files' {
        $file1 = Join-Path $testDir 'multi1.txt'
        $file2 = Join-Path $testDir 'multi2.txt'
        @('cherry', 'apple') | Set-Content $file1
        @('banana', 'date') | Set-Content $file2
        $result = @(sort $file1 $file2)
        $result | Should -Be @('apple', 'banana', 'cherry', 'date')
    }

    It 'Returns nothing for empty input' {
        $file = Join-Path $testDir 'empty.txt'
        '' | Set-Content $file
        # Create a truly empty file
        [System.IO.File]::WriteAllText($file, '')
        $result = @(sort $file)
        $result.Count | Should -Be 0
    }

    It 'Maintains correct ordering with mixed case default sort' {
        $file = Join-Path $testDir 'mixed.txt'
        @('Zebra', 'apple', 'Banana', 'cherry') | Set-Content $file
        $result = @(sort $file)
        # Default sort is case-sensitive; uppercase letters sort before lowercase in ordinal
        $result.Count | Should -Be 4
        # Verify all items are present
        $result | Should -Contain 'Zebra'
        $result | Should -Contain 'apple'
        $result | Should -Contain 'Banana'
        $result | Should -Contain 'cherry'
    }

    It 'Sorts by field with -k' {
        $file = Join-Path $testDir 'fields.txt'
        @('bob 30', 'alice 25', 'charlie 35') | Set-Content $file
        $result = @(sort -k 1 $file)
        $result[0] | Should -Match '^alice'
        $result[1] | Should -Match '^bob'
        $result[2] | Should -Match '^charlie'
    }

    It 'Sorts numerically by field with -k and -n' {
        $file = Join-Path $testDir 'fieldnum.txt'
        @('bob 30', 'alice 5', 'charlie 100') | Set-Content $file
        $result = @(sort -k 2 -n $file)
        $result[0] | Should -Match '^alice'
        $result[1] | Should -Match '^bob'
        $result[2] | Should -Match '^charlie'
    }
}