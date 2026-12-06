BeforeAll {
    . "$PSScriptRoot/../../src/commands/cp.ps1"
}

Describe 'cp' {
    BeforeEach {
        $script:testDir = Join-Path ([System.IO.Path]::GetTempPath()) "cp-tests-$(Get-Random)"
        New-Item -Path $script:testDir -ItemType Directory -Force | Out-Null
    }

    AfterEach {
        if (Test-Path $script:testDir) {
            Remove-Item -Path $script:testDir -Recurse -Force
        }
    }

    It 'Copies a single file' {
        $src = Join-Path $script:testDir 'source.txt'
        $dst = Join-Path $script:testDir 'dest.txt'
        Set-Content -Path $src -Value 'hello'
        cp $src $dst
        Test-Path $dst | Should -BeTrue
        Get-Content $dst | Should -Be 'hello'
    }

    It 'Copies multiple files to directory' {
        $f1 = Join-Path $script:testDir 'a.txt'
        $f2 = Join-Path $script:testDir 'b.txt'
        $destDir = Join-Path $script:testDir 'target'
        New-Item -Path $destDir -ItemType Directory | Out-Null
        Set-Content -Path $f1 -Value 'aaa'
        Set-Content -Path $f2 -Value 'bbb'
        cp $f1, $f2 $destDir
        Test-Path (Join-Path $destDir 'a.txt') | Should -BeTrue
        Test-Path (Join-Path $destDir 'b.txt') | Should -BeTrue
    }

    It 'Errors on directory without -r' {
        $srcDir = Join-Path $script:testDir 'srcdir'
        $dstDir = Join-Path $script:testDir 'dstdir'
        New-Item -Path $srcDir -ItemType Directory | Out-Null
        { cp $srcDir $dstDir 2>$null } | Should -Throw -ErrorId 'CpOmittingDirectory*'
    }

    It '-r copies directory recursively' {
        $srcDir = Join-Path $script:testDir 'srcdir'
        $dstDir = Join-Path $script:testDir 'dstdir'
        New-Item -Path $srcDir -ItemType Directory | Out-Null
        Set-Content -Path (Join-Path $srcDir 'file.txt') -Value 'nested'
        New-Item -Path (Join-Path $srcDir 'sub') -ItemType Directory | Out-Null
        Set-Content -Path (Join-Path $srcDir 'sub/deep.txt') -Value 'deep'
        cp -r $srcDir $dstDir
        Test-Path (Join-Path $dstDir 'file.txt') | Should -BeTrue
        Test-Path (Join-Path $dstDir 'sub/deep.txt') | Should -BeTrue
        Get-Content (Join-Path $dstDir 'sub/deep.txt') | Should -Be 'deep'
    }

    It '-f overwrites existing file' {
        $src = Join-Path $script:testDir 'src.txt'
        $dst = Join-Path $script:testDir 'dst.txt'
        Set-Content -Path $src -Value 'new'
        Set-Content -Path $dst -Value 'old'
        cp -f $src $dst
        Get-Content $dst | Should -Be 'new'
    }

    It '-n does not overwrite existing file' {
        $src = Join-Path $script:testDir 'src.txt'
        $dst = Join-Path $script:testDir 'dst.txt'
        Set-Content -Path $src -Value 'new'
        Set-Content -Path $dst -Value 'old'
        cp -n $src $dst
        Get-Content $dst | Should -Be 'old'
    }

    It '-v outputs copy operations' {
        $src = Join-Path $script:testDir 'verbose.txt'
        $dst = Join-Path $script:testDir 'verbose-dst.txt'
        Set-Content -Path $src -Value 'data'
        $output = cp -v $src $dst
        $output | Should -Match "verbose\.txt.*->.*verbose-dst\.txt"
    }

    It 'Nonexistent source produces error' {
        $missing = Join-Path $script:testDir 'nope.txt'
        $dst = Join-Path $script:testDir 'out.txt'
        { cp $missing $dst 2>$null } | Should -Throw -ErrorId 'CpSourceNotFound*'
    }

    It 'Destination directory must exist for multi-source' {
        $f1 = Join-Path $script:testDir 'x.txt'
        $f2 = Join-Path $script:testDir 'y.txt'
        $noDir = Join-Path $script:testDir 'nonexistent-dir'
        Set-Content -Path $f1 -Value 'x'
        Set-Content -Path $f2 -Value 'y'
        { cp $f1, $f2 $noDir 2>$null } | Should -Throw -ErrorId 'CpTargetNotDirectory*'
    }

    It 'Returns silently by default' {
        $src = Join-Path $script:testDir 'silent.txt'
        $dst = Join-Path $script:testDir 'silent-dst.txt'
        Set-Content -Path $src -Value 'quiet'
        $output = cp $src $dst 3>&1
        $output | Should -BeNullOrEmpty
    }
}