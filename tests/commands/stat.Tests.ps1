BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/stat.ps1"
}

Describe 'stat' {
    BeforeEach {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) "stat-test-$(New-Guid)"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null
        $file = Join-Path $testDir 'a.txt'
        Set-Content -LiteralPath $file -Value 'hello' -NoNewline
        $link = Join-Path $testDir 'link.txt'
        New-Item -ItemType SymbolicLink -Path $link -Target $file -Force | Out-Null
    }

    AfterEach {
        Remove-Item -Path $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'default output shows File, Size, Inode and times' {
        $result = @(stat $file)
        ($result -join "`n") | Should -Match "File: `"$([regex]::Escape($file))`""
        ($result -join "`n") | Should -Match 'Size: 5 '
        ($result -join "`n") | Should -Match 'Inode: \d+'
        ($result -join "`n") | Should -Match 'Access: \d{4}-\d{2}-\d{2}'
        ($result -join "`n") | Should -Match 'Modify: \d{4}-\d{2}-\d{2}'
        ($result -join "`n") | Should -Match 'Change: \d{4}-\d{2}-\d{2}'
    }

    It 'default output reports directory type' {
        $result = @(stat $testDir)
        ($result -join "`n") | Should -Match 'Size: \d+'
        $type = @(stat -c '%F' $testDir)
        $type[0] | Should -Be 'directory'
    }

    It '-c %n %s %F returns name, size and file type' {
        $result = @(stat -c '%n %s %F' $file)
        $result.Count | Should -Be 1
        $result[0] | Should -Be "$file 5 regular file"
    }

    It '-c %i %h %U %G returns inode, links, uid and group name' {
        $result = @(stat -c '%i %h %U %G' $file)
        $parts = $result[0] -split ' '
        $parts.Count | Should -Be 4
        $parts[0] | Should -Match '^\d+$'
        $parts[1] | Should -Match '^\d+$'
        $parts[2] | Should -Match '^\d+$'
        $parts[3] | Should -Not -BeNullOrEmpty
    }

    It '-c %a %A returns octal and human-readable modes' {
        $result = @(stat -c '%a %A' $file)
        $result[0] | Should -Match '^\d{3} [-dl][rwx-]{9}$'
    }

    It '-c %X %Y %Z returns epoch seconds' {
        $result = @(stat -c '%X %Y %Z' $file)
        $parts = $result[0] -split ' '
        $parts.Count | Should -Be 3
        foreach ($p in $parts) { $p | Should -Match '^\d+$'; [long]$p | Should -BeGreaterThan 0 }
    }

    It '-c %% is a literal percent' {
        $result = @(stat -c '100%% %n' $file)
        $result[0] | Should -Be "100% $file"
    }

    It '-c unknown directive is left as-is' {
        $result = @(stat -c '%q' $file)
        $result[0] | Should -Be '%q'
    }

    It '-t returns 10 fields in size,blocks,inode,device,links,uid,gid,atime,mtime,ctime order' {
        $result = @(stat -t $file)
        $result.Count | Should -Be 1
        $parts = $result[0] -split ' '
        $parts.Count | Should -Be 10
        $parts[0] | Should -Be '5'
        $parts[1] | Should -Match '^\d+$'
        $parts[2] | Should -Match '^\d+$'
        $parts[3] | Should -Match '^[0-9a-f]+$'
        $parts[4] | Should -Match '^\d+$'
        $parts[5] | Should -Match '^\d+$'
        $parts[6] | Should -Match '^\d+$'
        foreach ($p in $parts[7..9]) { $p | Should -Match '^\d+$'; [long]$p | Should -BeGreaterThan 0 }
    }

    It 'accepts multiple positional paths' {
        $other = Join-Path $testDir 'b.txt'
        Set-Content -LiteralPath $other -Value 'x' -NoNewline
        $result = @(stat -c '%n %s' $file $other)
        $result.Count | Should -Be 2
        $result[0] | Should -Be "$file 5"
        $result[1] | Should -Be "$other 1"
    }

    It 'accepts pipeline input of paths' {
        $result = @($file | stat -c '%n %s')
        $result.Count | Should -Be 1
        $result[0] | Should -Be "$file 5"
    }

    It 'accepts multiple piped paths' {
        $result = @($file, $testDir | stat -c '%F')
        $result.Count | Should -Be 2
        $result[0] | Should -Be 'regular file'
        $result[1] | Should -Be 'directory'
    }

    It 'without -L reports the link itself' {
        $result = @(stat -c '%F %s' $link)
        $result[0] | Should -Match '^symbolic link \d+$'
    }

    It '-L follows symlinks and reports the target' {
        $result = @(stat -L -c '%F %s' $link)
        $result[0] | Should -Be 'regular file 5'
    }

    It 'errors on missing path' {
        $result = @(stat (Join-Path $testDir 'nope.txt') -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It 'errors with no operand' {
        $result = @(stat -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It '-f reports file system status via Get-PSDrive' {
        $result = @(stat -f $testDir)
        ($result -join "`n") | Should -Match 'Block size: \d+'
        ($result -join "`n") | Should -Match 'Blocks: Total: \d+'
        ($result -join "`n") | Should -Match 'Inodes:'
    }

    It '-f works for /' {
        $result = @(stat -f /)
        ($result -join "`n") | Should -Match 'File: "/"'
        ($result -join "`n") | Should -Match 'Blocks: Total: \d+'
    }

    It '-f accepts pipeline input' {
        $result = @('/' | stat -f)
        ($result -join "`n") | Should -Match 'Block size:'
    }

    It '-f -c uses file system format directives' {
        $result = @(stat -f -c '%n %s %T' /)
        $result.Count | Should -Be 1
        $result[0] | Should -Match '^/ \d+ \S+$'
    }
}
