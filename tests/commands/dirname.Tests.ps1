BeforeAll {
    . (Join-Path $PSScriptRoot '../../src/commands/dirname.ps1')
}

Describe 'dirname' {
    Context 'Basic behavior' {
        It 'Returns directory part of a path' {
            dirname '/home/user/file.txt' | Should -Be '/home/user'
        }

        It 'Returns . for bare filename' {
            dirname 'file.txt' | Should -Be '.'
        }

        It 'Returns / for top-level file' {
            dirname '/file.txt' | Should -Be '/'
        }

        It 'Returns / for root' {
            dirname '/' | Should -Be '/'
        }

        It 'Strips trailing slashes before removing last component' {
            dirname '/home/user/' | Should -Be '/home'
        }

        It 'Returns . for empty string' {
            dirname '' | Should -Be '.'
        }

        It 'Returns . for single component with trailing slash' {
            dirname 'foo/' | Should -Be '.'
        }

        It 'Handles relative paths' {
            dirname 'foo/bar/baz' | Should -Be 'foo/bar'
        }

        It 'Output is a string' {
            (dirname '/a/b') | Should -BeOfType [string]
        }
    }

    Context 'Multiple arguments' {
        It 'Processes all positional arguments' {
            $result = @(dirname '/a/b/c' '/x/y' 'z')
            $result | Should -Be @('/a/b', '/x', '.')
        }
    }

    Context '-z flag' {
        It '-z terminates each result with NUL' {
            $result = @(dirname -z '/a/b/c' '/x/y')
            $result[0] | Should -Be "/a/b`0"
            $result[1] | Should -Be "/x`0"
        }

        It '-z emits a warning' {
            $null = dirname -z '/a/b' -WarningVariable wv
            $wv | Should -Not -BeNullOrEmpty
            ($wv | Out-String) | Should -Match 'dirname'
        }

        It '-z without -z flag has no NUL terminator' {
            (dirname '/a/b') | Should -Be '/a'
        }
    }

    Context 'Pipeline input' {
        It 'Accepts piped paths' {
            '/a/b/c.txt' | dirname | Should -Be '/a/b'
        }

        It 'Pipes multiple paths' {
            $paths = @('/a/b/c', '/x/y')
            $result = @($paths | dirname)
            $result | Should -Be @('/a/b', '/x')
        }

        It 'Pipeline with -z terminates with NUL' {
            $result = @('/a/b' | dirname -z)
            $result[0] | Should -Be "/a`0"
        }
    }

    Context 'Error cases' {
        It 'No arguments writes an error and no output' {
            $result = dirname -ErrorVariable ev
            $result | Should -BeNullOrEmpty
            $ev | Should -Not -BeNullOrEmpty
        }
    }
}
