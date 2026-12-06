BeforeAll {
    # Dot-source the command directly; psd1 exports are handled at integration
    . "$PSScriptRoot/../../src/commands/chmod.ps1"
}

Describe 'chmod' {
    BeforeEach {
        $testDir = Join-Path $TestDrive "chmod-$([guid]::NewGuid().ToString('N'))"
        New-Item -Path $testDir -ItemType Directory | Out-Null
    }

    It 'octal 755 on a file updates UnixFileMode' {
        $f = Join-Path $testDir 'a.txt'
        Set-Content -Path $f -Value 'x'
        chmod 755 $f
        (Get-Item $f).UnixFileMode.ToString() | Should -Match 'UserRead'
        (Get-Item $f).UnixFileMode -band [System.IO.UnixFileMode]::UserExecute | Should -Be ([System.IO.UnixFileMode]::UserExecute)
        (Get-Item $f).UnixFileMode -band [System.IO.UnixFileMode]::GroupWrite | Should -Be ([System.IO.UnixFileMode]::None)
    }

    It 'octal 644 removes execute bits' {
        $f = Join-Path $testDir 'b.txt'
        Set-Content -Path $f -Value 'x'
        chmod 755 $f
        chmod 644 $f
        $mode = (Get-Item $f).UnixFileMode
        $mode -band [System.IO.UnixFileMode]::UserExecute | Should -Be ([System.IO.UnixFileMode]::None)
        $mode -band [System.IO.UnixFileMode]::GroupWrite | Should -Be ([System.IO.UnixFileMode]::None)
        $mode -band [System.IO.UnixFileMode]::UserWrite | Should -Be ([System.IO.UnixFileMode]::UserWrite)
    }

    It 'u+x adds execute for owner' {
        $f = Join-Path $testDir 'c.sh'
        Set-Content -Path $f -Value 'x'
        chmod 644 $f
        chmod u+x $f
        $mode = (Get-Item $f).UnixFileMode
        $mode -band [System.IO.UnixFileMode]::UserExecute | Should -Be ([System.IO.UnixFileMode]::UserExecute)
        $mode -band [System.IO.UnixFileMode]::GroupExecute | Should -Be ([System.IO.UnixFileMode]::None)
    }

    It 'a+r adds read for all' {
        $f = Join-Path $testDir 'd.txt'
        Set-Content -Path $f -Value 'x'
        chmod 600 $f
        chmod a+r $f
        $mode = (Get-Item $f).UnixFileMode
        $mode -band [System.IO.UnixFileMode]::GroupRead | Should -Be ([System.IO.UnixFileMode]::GroupRead)
        $mode -band [System.IO.UnixFileMode]::OtherRead | Should -Be ([System.IO.UnixFileMode]::OtherRead)
        $mode -band [System.IO.UnixFileMode]::OtherWrite | Should -Be ([System.IO.UnixFileMode]::None)
    }

    It 'go-w removes write for group/other' {
        $f = Join-Path $testDir 'e.txt'
        Set-Content -Path $f -Value 'x'
        chmod 666 $f
        chmod go-w $f
        $mode = (Get-Item $f).UnixFileMode
        $mode -band [System.IO.UnixFileMode]::GroupWrite | Should -Be ([System.IO.UnixFileMode]::None)
        $mode -band [System.IO.UnixFileMode]::OtherWrite | Should -Be ([System.IO.UnixFileMode]::None)
        $mode -band [System.IO.UnixFileMode]::UserWrite | Should -Be ([System.IO.UnixFileMode]::UserWrite)
    }

    It 'accepts multiple files at once' {
        $f1 = Join-Path $testDir 'f1.txt'
        $f2 = Join-Path $testDir 'f2.txt'
        Set-Content $f1 'x'; Set-Content $f2 'y'
        chmod 600 $f1 $f2
        (Get-Item $f1).UnixFileMode -band [System.IO.UnixFileMode]::GroupRead | Should -Be ([System.IO.UnixFileMode]::None)
        (Get-Item $f2).UnixFileMode -band [System.IO.UnixFileMode]::GroupRead | Should -Be ([System.IO.UnixFileMode]::None)
    }

    It '-R applies to directory contents' {
        $sub = Join-Path $testDir 'sub'
        New-Item -Path $sub -ItemType Directory | Out-Null
        $f = Join-Path $sub 'inner.txt'
        Set-Content $f 'x'
        chmod 644 $f
        chmod -R 755 $sub
        (Get-Item $f).UnixFileMode -band [System.IO.UnixFileMode]::UserExecute | Should -Be ([System.IO.UnixFileMode]::UserExecute)
        (Get-Item $sub).UnixFileMode -band [System.IO.UnixFileMode]::GroupExecute | Should -Be ([System.IO.UnixFileMode]::GroupExecute)
    }

    It '-v outputs processed file names' {
        $f = Join-Path $testDir 'g.txt'
        Set-Content $f 'x'
        $out = chmod -v 755 $f
        ($out -join "`n") | Should -Match 'g\.txt'
    }

    It 'nonexistent path produces an error' {
        $missing = Join-Path $testDir 'nope.txt'
        { chmod 644 $missing -ErrorAction Stop } | Should -Throw
    }

    It '--reference copies mode from another file' {
        $ref = Join-Path $testDir 'ref.txt'
        $tgt = Join-Path $testDir 'tgt.txt'
        Set-Content $ref 'x'; Set-Content $tgt 'x'
        chmod 600 $ref
        chmod 777 $tgt
        chmod --reference $ref $tgt
        (Get-Item $tgt).UnixFileMode.ToString() | Should -Be (Get-Item $ref).UnixFileMode.ToString()
    }

    It 'symbolic u=rw sets exact owner bits' {
        $f = Join-Path $testDir 'h.txt'
        Set-Content $f 'x'
        chmod 755 $f
        chmod u=rw $f
        $mode = (Get-Item $f).UnixFileMode
        $mode -band [System.IO.UnixFileMode]::UserExecute | Should -Be ([System.IO.UnixFileMode]::None)
        $mode -band [System.IO.UnixFileMode]::UserWrite | Should -Be ([System.IO.UnixFileMode]::UserWrite)
        $mode -band [System.IO.UnixFileMode]::GroupRead | Should -Be ([System.IO.UnixFileMode]::GroupRead)
    }

    It 'is silent by default' {
        $f = Join-Path $testDir 'i.txt'
        Set-Content $f 'x'
        $out = chmod 755 $f
        $out | Should -BeNullOrEmpty
    }

    It 'invalid mode produces an error' {
        $f = Join-Path $testDir 'j.txt'
        Set-Content $f 'x'
        { chmod 999 $f -ErrorAction Stop } | Should -Throw
        { chmod qqq $f -ErrorAction Stop } | Should -Throw
    }
}
