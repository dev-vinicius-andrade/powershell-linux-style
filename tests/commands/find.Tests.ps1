BeforeAll {
    Import-Module "$PSScriptRoot/../../powershell-linux-style.psd1" -Force
    # Dot-source find.ps1 directly since it may not be in FunctionsToExport yet
    . "$PSScriptRoot/../../src/commands/find.ps1"
}

Describe 'find' {
    BeforeEach {
        $script:testDir = Join-Path ([System.IO.Path]::GetTempPath()) "find-test-$(New-Guid)"
        New-Item -ItemType Directory -Path $script:testDir -Force | Out-Null
        New-Item -ItemType File -Path "$script:testDir/file1.txt" -Force | Out-Null
        New-Item -ItemType File -Path "$script:testDir/file2.log" -Force | Out-Null
        New-Item -ItemType Directory -Path "$script:testDir/subdir" -Force | Out-Null
        New-Item -ItemType File -Path "$script:testDir/subdir/nested.txt" -Force | Out-Null
        New-Item -ItemType Directory -Path "$script:testDir/subdir/deep" -Force | Out-Null
        New-Item -ItemType File -Path "$script:testDir/subdir/deep/deepfile.txt" -Force | Out-Null
    }

    AfterEach {
        Remove-Item -Path $script:testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'finds all files and dirs recursively by default' {
        $result = @(find $script:testDir)
        # Should find: file1.txt, file2.log, subdir, nested.txt, deep, deepfile.txt = 6 items
        $result.Count | Should -Be 6
    }

    It 'filters by name pattern with -name' {
        $result = @(find $script:testDir -name "*.txt")
        $result.Count | Should -Be 3
        $result | ForEach-Object { $_ | Should -Match '\.txt$' }
    }

    It 'finds only files with -type f' {
        $result = @(find $script:testDir -type f)
        $result.Count | Should -Be 4
        $result | ForEach-Object { Test-Path $_ -PathType Leaf | Should -BeTrue }
    }

    It 'finds only directories with -type d' {
        $result = @(find $script:testDir -type d)
        $result.Count | Should -Be 2
        $result | ForEach-Object { Test-Path $_ -PathType Container | Should -BeTrue }
    }

    It 'limits depth with -maxdepth 0' {
        $result = @(find $script:testDir -maxdepth 0)
        # Depth 0 in PS = immediate children only: file1.txt, file2.log, subdir
        $result.Count | Should -Be 3
    }

    It 'matches case-insensitively with -iname' {
        # Create a file with uppercase extension
        New-Item -ItemType File -Path "$script:testDir/UPPER.TXT" -Force | Out-Null
        $result = @(find $script:testDir -iname "*.txt")
        # Should match file1.txt, nested.txt, deepfile.txt, UPPER.TXT
        $result.Count | Should -Be 4
    }

    It 'accepts specific path argument' {
        $subPath = Join-Path $script:testDir "subdir"
        $result = @(find $subPath)
        # Should find: nested.txt, deep, deepfile.txt = 3 items
        $result.Count | Should -Be 3
    }

    It 'returns full paths' {
        $result = @(find $script:testDir -name "file1.txt")
        $result.Count | Should -Be 1
        $result[0] | Should -BeExactly (Join-Path $script:testDir "file1.txt")
        [System.IO.Path]::IsPathRooted($result[0]) | Should -BeTrue
    }

    It 'returns nothing for empty directory' {
        $emptyDir = Join-Path $script:testDir "empty"
        New-Item -ItemType Directory -Path $emptyDir -Force | Out-Null
        $result = @(find $emptyDir)
        $result.Count | Should -Be 0
    }

    It 'produces no error or output for nonexistent path' {
        $fakePath = Join-Path $script:testDir "does-not-exist"
        $result = @(find $fakePath 2>&1)
        $errors = @($result | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
        $errors.Count | Should -Be 0
        $output = @($result | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
        $output.Count | Should -Be 0
    }

    It 'combines -name and -type filters' {
        $result = @(find $script:testDir -name "*.txt" -type f)
        $result.Count | Should -Be 3
        $result | ForEach-Object {
            ($_ | Split-Path -Leaf) | Should -Match '\.txt$'
            Test-Path $_ -PathType Leaf | Should -BeTrue
        }
    }
}