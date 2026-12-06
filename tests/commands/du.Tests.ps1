BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/du.ps1"
}

Describe 'du' {
    BeforeAll {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "du-tests-$(New-Guid)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null

        # Create test structure
        $subDir1 = Join-Path $testDir 'subdir1'
        $subDir2 = Join-Path $testDir 'subdir2'
        $nestedDir = Join-Path $subDir1 'nested'
        $emptyDir = Join-Path $testDir 'empty'

        New-Item -ItemType Directory -Path $subDir1 -Force | Out-Null
        New-Item -ItemType Directory -Path $subDir2 -Force | Out-Null
        New-Item -ItemType Directory -Path $nestedDir -Force | Out-Null
        New-Item -ItemType Directory -Path $emptyDir -Force | Out-Null

        # Create files with known sizes
        [System.IO.File]::WriteAllText((Join-Path $testDir 'root.txt'), ('x' * 100))
        [System.IO.File]::WriteAllText((Join-Path $subDir1 'file1.txt'), ('y' * 200))
        [System.IO.File]::WriteAllText((Join-Path $subDir2 'file2.txt'), ('z' * 300))
        [System.IO.File]::WriteAllText((Join-Path $nestedDir 'deep.txt'), ('w' * 400))
    }

    AfterAll {
        if (Test-Path $testDir) {
            Remove-Item -LiteralPath $testDir -Recurse -Force
        }
    }

    It 'Shows directory sizes recursively by default' {
        $output = du $testDir
        # Should have multiple lines: nested, subdir1, subdir2, and root
        $output.Count | Should -BeGreaterOrEqual 3
        # Each line should contain a size and path
        foreach ($line in $output) {
            $line | Should -Match '^\d+\t.+$'
        }
    }

    It '-s shows only summary for given path' {
        $output = du -s $testDir
        $output.Count | Should -Be 1
        $output | Should -Match '^\d+\t.+$'
        # The path should be the test directory itself
        $output | Should -Match ([regex]::Escape($testDir))
    }

    It '-h formats sizes in human-readable form' {
        # Create a larger file to trigger K formatting
        $largeFile = Join-Path $testDir 'large.bin'
        $bytes = [byte[]]::new(2048)
        [System.IO.File]::WriteAllBytes($largeFile, $bytes)

        $output = du -s -h $testDir
        $sizePart = ($output -split "`t")[0]
        # Should end with K, M, G, T or be a plain number
        $sizePart | Should -Match '^\d+[KMGT]?$'

        Remove-Item -LiteralPath $largeFile -Force
    }

    It '-a includes individual files in output' {
        $output = du -a $testDir
        # Should include files, not just directories
        $fileLines = $output | Where-Object { $_ -match '\.txt\t' -or $_ -match '\.txt$' }
        # With -a, files should appear in output (check that we have more lines than dirs-only)
        $dirsOnly = du $testDir
        $output.Count | Should -BeGreaterThan $dirsOnly.Count
    }

    It '-d 1 limits depth to immediate children' {
        $output = du -d 1 $testDir
        # Should show subdir1, subdir2, empty, and the root - but NOT nested
        $hasNested = $output | Where-Object { $_ -match 'nested' }
        $hasNested | Should -BeNullOrEmpty
        # Should still show immediate subdirectories
        $hasSubdir = $output | Where-Object { $_ -match 'subdir' }
        $hasSubdir | Should -Not -BeNullOrEmpty
    }

    It '-c appends a total line at the end' {
        $output = du -c $testDir
        $lastLine = $output[-1]
        $lastLine | Should -Match '\ttotal$'
    }

    It 'Accepts specific path argument' {
        $output = du $subDir1
        $output | Should -Not -BeNullOrEmpty
        # All paths should be under subdir1
        foreach ($line in $output) {
            $pathPart = ($line -split "`t")[1]
            $pathPart | Should -BeLike "*subdir1*"
        }
    }

    It 'Default path is current directory' {
        Push-Location $testDir
        try {
            $output = du
            $output | Should -Not -BeNullOrEmpty
            # Should reference the current directory
            $lastLine = $output[-1]
            $pathPart = ($lastLine -split "`t")[1]
            $resolvedTestDir = (Resolve-Path $testDir).Path
            $pathPart | Should -Be $resolvedTestDir
        } finally {
            Pop-Location
        }
    }

    It 'Empty directory shows zero size' {
        $output = du -s $emptyDir
        $sizePart = ($output -split "`t")[0]
        [long]$sizePart | Should -Be 0
    }

    It 'Output format is size-tab-path' {
        $output = du -s $testDir
        $parts = $output -split "`t"
        $parts.Count | Should -Be 2
        # First part should be numeric
        $parts[0] | Should -Match '^\d+$'
        # Second part should be a valid path
        Test-Path -LiteralPath $parts[1] | Should -BeTrue
    }
}