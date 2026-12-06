BeforeAll {
    . "$PSScriptRoot/../../src/commands/rm.ps1"
}

Describe 'rm' {
    BeforeEach {
        $script:testDir = Join-Path ([System.IO.Path]::GetTempPath()) "rm-tests-$(Get-Random)"
        New-Item -Path $script:testDir -ItemType Directory -Force | Out-Null
    }

    AfterEach {
        if (Test-Path $script:testDir) {
            Remove-Item -Path $script:testDir -Recurse -Force
        }
    }

    It 'Removes a single file' {
        $file = Join-Path $script:testDir 'single.txt'
        New-Item -Path $file -ItemType File -Force | Out-Null
        rm $file
        Test-Path $file | Should -BeFalse
    }

    It 'Removes multiple files' {
        $f1 = Join-Path $script:testDir 'multi1.txt'
        $f2 = Join-Path $script:testDir 'multi2.txt'
        $f3 = Join-Path $script:testDir 'multi3.txt'
        New-Item -Path $f1 -ItemType File -Force | Out-Null
        New-Item -Path $f2 -ItemType File -Force | Out-Null
        New-Item -Path $f3 -ItemType File -Force | Out-Null
        rm $f1 $f2 $f3
        Test-Path $f1 | Should -BeFalse
        Test-Path $f2 | Should -BeFalse
        Test-Path $f3 | Should -BeFalse
    }

    It 'Errors on directory without -r' {
        $dir = Join-Path $script:testDir 'somedir'
        New-Item -Path $dir -ItemType Directory -Force | Out-Null
        { rm $dir 2>$null } | Should -Throw
        # Directory should still exist
        Test-Path $dir | Should -BeTrue
    }

    It '-r removes directory recursively' {
        $dir = Join-Path $script:testDir 'recursivedir'
        New-Item -Path $dir -ItemType Directory -Force | Out-Null
        New-Item -Path (Join-Path $dir 'child.txt') -ItemType File -Force | Out-Null
        $subdir = Join-Path $dir 'sub'
        New-Item -Path $subdir -ItemType Directory -Force | Out-Null
        New-Item -Path (Join-Path $subdir 'nested.txt') -ItemType File -Force | Out-Null
        rm -r $dir
        Test-Path $dir | Should -BeFalse
    }

    It '-f suppresses error for nonexistent file' {
        $missing = Join-Path $script:testDir 'doesnotexist.txt'
        { rm -f $missing } | Should -Not -Throw
    }

    It '-v outputs removed file names' {
        $file = Join-Path $script:testDir 'verbose.txt'
        New-Item -Path $file -ItemType File -Force | Out-Null
        $output = rm -v $file
        $output | Should -Match "removed"
        $output | Should -Match "verbose\.txt"
    }

    It 'Nonexistent file without -f produces error' {
        $missing = Join-Path $script:testDir 'nope.txt'
        { rm $missing 2>$null } | Should -Throw
    }

    It 'Empty directory with -r succeeds' {
        $dir = Join-Path $script:testDir 'emptydir'
        New-Item -Path $dir -ItemType Directory -Force | Out-Null
        rm -r $dir
        Test-Path $dir | Should -BeFalse
    }

    It 'Pipeline path input works' {
        $file = Join-Path $script:testDir 'piped.txt'
        New-Item -Path $file -ItemType File -Force | Out-Null
        $file | rm
        Test-Path $file | Should -BeFalse
    }

    It 'Returns silently by default (no stdout)' {
        $file = Join-Path $script:testDir 'silent.txt'
        New-Item -Path $file -ItemType File -Force | Out-Null
        $output = rm $file 2>$null
        $output | Should -BeNullOrEmpty
    }
}