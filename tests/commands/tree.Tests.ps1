BeforeAll {
    # Import the root module directly: tree is not yet listed in the psd1
    # FunctionsToExport (psd1 is not to be modified for this task).
    Import-Module "$PSScriptRoot/../../powershell-linux-style.psm1" -Force
}

Describe 'tree' {
    BeforeEach {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "tree-test-$(New-Guid)"
        New-Item -ItemType Directory -Path "$testDir/sub" -Force | Out-Null
        New-Item -ItemType Directory -Path "$testDir/sub/deep" -Force | Out-Null
        New-Item -ItemType File -Path "$testDir/a.txt" -Force | Out-Null
        New-Item -ItemType File -Path "$testDir/b.log" -Force | Out-Null
        New-Item -ItemType File -Path "$testDir/.hidden" -Force | Out-Null
        New-Item -ItemType File -Path "$testDir/sub/c.txt" -Force | Out-Null
        New-Item -ItemType File -Path "$testDir/sub/deep/d.txt" -Force | Out-Null
    }

    AfterEach {
        Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'prints root and tree branches' {
        $result = @(tree $testDir)
        $result[0] | Should -Be $testDir
        ($result -join "`n") | Should -Match '├── a\.txt'
        ($result -join "`n") | Should -Match 'sub'
    }

    It 'uses last-child branch for final entry' {
        $result = @(tree $testDir)
        ($result -join "`n") | Should -Match '└──'
    }

    It 'prints summary line with counts' {
        $result = @(tree $testDir)
        $result[-1] | Should -Match '^\d+ directories, \d+ files$'
        # Visible: sub, deep (2 dirs); a.txt, b.log, c.txt, d.txt (4 files). .hidden excluded.
        $result[-1] | Should -Be '2 directories, 4 files'
    }

    It 'hides dotfiles by default and shows them with -a' {
        $default = @(tree $testDir)
        ($default -join "`n") | Should -Not -Match '\.hidden'
        $all = @(tree -a $testDir)
        ($all -join "`n") | Should -Match '\.hidden'
        $all[-1] | Should -Be '2 directories, 5 files'
    }

    It 'shows directories only with -d' {
        $result = @(tree -d $testDir)
        ($result -join "`n") | Should -Not -Match 'a\.txt'
        ($result -join "`n") | Should -Match 'sub'
        $result[-1] | Should -Be '2 directories, 0 files'
    }

    It 'limits depth with -L 1' {
        $result = @(tree -L 1 $testDir)
        ($result -join "`n") | Should -Not -Match 'deep'
        ($result -join "`n") | Should -Not -Match 'c\.txt'
        ($result -join "`n") | Should -Match 'a\.txt'
        $result[-1] | Should -Be '1 directories, 2 files'
    }

    It 'shows only root with -L 0' {
        $result = @(tree -L 0 $testDir)
        $result.Count | Should -Be 3 # root, blank, summary
        $result[-1] | Should -Be '0 directories, 0 files'
    }

    It 'ignores comma-separated patterns with -I' {
        $result = @(tree -I '*.log,*.txt' $testDir)
        ($result -join "`n") | Should -Not -Match 'a\.txt'
        ($result -join "`n") | Should -Not -Match 'b\.log'
        ($result -join "`n") | Should -Match 'sub'
        $result[-1] | Should -Be '2 directories, 0 files'
    }

    It 'ignores a directory with -I and does not descend into it' {
        $result = @(tree -I 'sub' $testDir)
        ($result -join "`n") | Should -Not -Match 'sub'
        ($result -join "`n") | Should -Not -Match 'c\.txt'
        $result[-1] | Should -Be '0 directories, 2 files'
    }

    It 'filters files with -P' {
        $result = @(tree -P '*.txt' $testDir)
        ($result -join "`n") | Should -Match 'a\.txt'
        ($result -join "`n") | Should -Not -Match 'b\.log'
        ($result -join "`n") | Should -Match 'c\.txt'
        $result[-1] | Should -Be '2 directories, 3 files'
    }

    It 'accepts pipeline input of paths' {
        $result = @($testDir | tree)
        $result[0] | Should -Be $testDir
        $result[-1] | Should -Match 'directories, .* files'
    }

    It 'errors on missing path' {
        $result = @(tree "$testDir/does-not-exist" -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It 'prints a single file root' {
        $result = @(tree "$testDir/a.txt")
        $result[0] | Should -Be "$testDir/a.txt"
        $result[-1] | Should -Be '0 directories, 1 files'
    }

    It 'accepts bundled flags -ad' {
        $result = @(tree -ad $testDir)
        ($result -join "`n") | Should -Match 'sub'
        ($result -join "`n") | Should -Not -Match 'a\.txt'
        $result[-1] | Should -Be '2 directories, 0 files'
    }
}
