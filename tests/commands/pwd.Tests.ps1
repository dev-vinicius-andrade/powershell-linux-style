BeforeAll {
    $commandPath = Join-Path $PSScriptRoot '../../src/commands/pwd.ps1'
    . $commandPath
    # Builtin alias pwd -> Get-Location shadows the function (alias
    # precedence over function); remove it so tests exercise pwd.ps1.
    Remove-Item -Path Alias:pwd -Force -ErrorAction SilentlyContinue
}

AfterAll {
    Set-Alias -Name pwd -Value Get-Location -Scope Global -ErrorAction SilentlyContinue
}

Describe 'pwd' {
    Context 'Default behavior' {
        It 'Prints the current working directory' {
            $result = pwd
            $result | Should -Be (Get-Location).Path
        }

        It 'Matches Get-Location' {
            $result = pwd
            $result | Should -Be ((Get-Location).Path)
        }

        It 'Returns an absolute path' {
            $result = pwd
            [System.IO.Path]::IsPathRooted($result) | Should -BeTrue
            $result | Should -Match '^/'
        }

        It 'Output is a string' {
            $result = pwd
            $result | Should -BeOfType [string]
        }

        It 'Returns a single value' {
            $result = @(pwd)
            $result.Count | Should -Be 1
        }
    }

    Context 'Logical flag (-L)' {
        It '-L returns a path' {
            $result = pwd -L
            $result | Should -Not -BeNullOrEmpty
            [System.IO.Path]::IsPathRooted($result) | Should -BeTrue
        }

        It '-L matches the current directory' {
            $result = pwd -L
            $result | Should -Be (Get-Location).Path
        }
    }

    Context 'Physical flag (-P)' {
        It '-P returns a path' {
            $result = pwd -P
            $result | Should -Not -BeNullOrEmpty
            [System.IO.Path]::IsPathRooted($result) | Should -BeTrue
        }

        It '-P matches the current directory when no symlinks are involved' {
            $result = pwd -P
            $result | Should -Be (Get-Location).Path
        }

        It '-P resolves symlinks while -L preserves them' {
            $realDir = Join-Path $env:TMPDIR "pwd-test-real-$(Get-Random)"
            $linkDir = Join-Path $env:TMPDIR "pwd-test-link-$(Get-Random)"
            $originalLocation = Get-Location
            try {
                New-Item -ItemType Directory -Path $realDir -Force | Out-Null
                New-Item -ItemType SymbolicLink -Path $linkDir -Target $realDir | Out-Null

                Set-Location $linkDir

                $logical = pwd -L
                $physical = pwd -P

                $logical | Should -Be $linkDir
                $physical | Should -Be $realDir
            } finally {
                Set-Location $originalLocation
                Remove-Item -LiteralPath $linkDir -Force -ErrorAction SilentlyContinue
                Remove-Item -LiteralPath $realDir -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    }

    Context 'Pipeline input' {
        It 'Accepts pipeline input and ignores it' {
            $result = 'ignored' | pwd
            $result | Should -Be (Get-Location).Path
        }

        It 'Outputs once for multiple pipeline items' {
            $result = @('a', 'b', 'c' | pwd)
            $result.Count | Should -Be 1
            $result[0] | Should -Be (Get-Location).Path
        }
    }

    Context 'After Set-Location' {
        It 'Reflects the new location after Set-Location' {
            $target = Join-Path $env:TMPDIR "pwd-test-target-$(Get-Random)"
            $originalLocation = Get-Location
            try {
                New-Item -ItemType Directory -Path $target -Force | Out-Null
                Set-Location $target
                $result = pwd
                $result | Should -Be $target
            } finally {
                Set-Location $originalLocation
                Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    }
}
