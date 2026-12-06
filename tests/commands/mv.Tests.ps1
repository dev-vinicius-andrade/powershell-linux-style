BeforeAll {
    . "$PSScriptRoot/../../src/commands/mv.ps1"
}

Describe 'mv' {
    BeforeEach {
        $script:testDir = Join-Path ([System.IO.Path]::GetTempPath()) "mv-tests-$(Get-Random)"
        New-Item -Path $script:testDir -ItemType Directory -Force | Out-Null
    }

    AfterEach {
        if (Test-Path $script:testDir) {
            Remove-Item -Path $script:testDir -Recurse -Force
        }
    }

    It 'Moves/renames a single file' {
        $source = Join-Path $script:testDir 'source.txt'
        $dest = Join-Path $script:testDir 'dest.txt'
        Set-Content -Path $source -Value 'hello'
        mv $source $dest
        Test-Path $source | Should -BeFalse
        Test-Path $dest | Should -BeTrue
        Get-Content $dest | Should -Be 'hello'
    }

    It 'Moves multiple files to directory' {
        $f1 = Join-Path $script:testDir 'a.txt'
        $f2 = Join-Path $script:testDir 'b.txt'
        $targetDir = Join-Path $script:testDir 'target'
        New-Item -Path $targetDir -ItemType Directory -Force | Out-Null
        Set-Content -Path $f1 -Value 'aaa'
        Set-Content -Path $f2 -Value 'bbb'
        mv $f1, $f2 $targetDir
        Test-Path $f1 | Should -BeFalse
        Test-Path $f2 | Should -BeFalse
        Test-Path (Join-Path $targetDir 'a.txt') | Should -BeTrue
        Test-Path (Join-Path $targetDir 'b.txt') | Should -BeTrue
    }

    It 'Moves a directory' {
        $srcDir = Join-Path $script:testDir 'srcdir'
        $dstDir = Join-Path $script:testDir 'dstdir'
        New-Item -Path $srcDir -ItemType Directory -Force | Out-Null
        Set-Content -Path (Join-Path $srcDir 'inner.txt') -Value 'inside'
        mv $srcDir $dstDir
        Test-Path $srcDir | Should -BeFalse
        Test-Path $dstDir | Should -BeTrue
        Get-Content (Join-Path $dstDir 'inner.txt') | Should -Be 'inside'
    }

    It '-f overwrites existing file' {
        $source = Join-Path $script:testDir 'src.txt'
        $dest = Join-Path $script:testDir 'existing.txt'
        Set-Content -Path $source -Value 'new content'
        Set-Content -Path $dest -Value 'old content'
        mv -f $source $dest
        Test-Path $source | Should -BeFalse
        Get-Content $dest | Should -Be 'new content'
    }

    It '-n does not overwrite existing file' {
        $source = Join-Path $script:testDir 'src.txt'
        $dest = Join-Path $script:testDir 'existing.txt'
        Set-Content -Path $source -Value 'new content'
        Set-Content -Path $dest -Value 'old content'
        mv -n $source $dest
        # Source should still exist since move was skipped
        Test-Path $source | Should -BeTrue
        Get-Content $dest | Should -Be 'old content'
    }

    It '-v outputs move operations' {
        $source = Join-Path $script:testDir 'verbose-src.txt'
        $dest = Join-Path $script:testDir 'verbose-dst.txt'
        Set-Content -Path $source -Value 'data'
        $output = mv -v $source $dest 6>&1
        $output | Should -Match "'$([regex]::Escape($source))' -> '$([regex]::Escape($dest))'"
    }

    It 'Nonexistent source produces error' {
        $missing = Join-Path $script:testDir 'doesnotexist.txt'
        $dest = Join-Path $script:testDir 'dest.txt'
        { mv $missing $dest -ErrorAction Stop } | Should -Throw
    }

    It 'Destination directory must exist for multi-source' {
        $f1 = Join-Path $script:testDir 'x.txt'
        $f2 = Join-Path $script:testDir 'y.txt'
        $nonDir = Join-Path $script:testDir 'nodir'
        Set-Content -Path $f1 -Value 'x'
        Set-Content -Path $f2 -Value 'y'
        { mv $f1, $f2 $nonDir -ErrorAction Stop } | Should -Throw
    }

    It 'Rename within same directory works' {
        $original = Join-Path $script:testDir 'original.txt'
        $renamed = Join-Path $script:testDir 'renamed.txt'
        Set-Content -Path $original -Value 'rename me'
        mv $original $renamed
        Test-Path $original | Should -BeFalse
        Test-Path $renamed | Should -BeTrue
        Get-Content $renamed | Should -Be 'rename me'
    }

    It 'Returns silently by default' {
        $source = Join-Path $script:testDir 'silent-src.txt'
        $dest = Join-Path $script:testDir 'silent-dst.txt'
        Set-Content -Path $source -Value 'quiet'
        $output = mv $source $dest 4>&1
        $output | Should -BeNullOrEmpty
    }
}