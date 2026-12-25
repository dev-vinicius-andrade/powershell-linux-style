BeforeAll {
    . (Join-Path $PSScriptRoot '../../src/commands/basename.ps1')
}

Describe 'basename' {
    Context 'Basic behavior' {
        It 'Returns last component of a path' {
            basename '/home/user/file.txt' | Should -Be 'file.txt'
        }

        It 'Returns bare filename unchanged' {
            basename 'file.txt' | Should -Be 'file.txt'
        }

        It 'Strips trailing slashes' {
            basename '/home/user/' | Should -Be 'user'
        }

        It 'Returns / for root' {
            basename '/' | Should -Be '/'
        }

        It 'Returns . for dot' {
            basename '.' | Should -Be '.'
        }

        It 'Returns .. for dot-dot' {
            basename '..' | Should -Be '..'
        }

        It 'Returns . for empty string' {
            basename '' | Should -Be '.'
        }

        It 'Output is a string' {
            (basename '/a/b') | Should -BeOfType [string]
        }
    }

    Context '-a flag' {
        It 'Without -a only first argument is processed' {
            @(basename '/a/one' '/b/two').Count | Should -Be 1
            basename '/a/one' '/b/two' | Should -Be 'one'
        }

        It '-a processes all arguments' {
            $result = @(basename -a '/a/one' '/b/two' 'three')
            $result | Should -Be @('one', 'two', 'three')
        }
    }

    Context '-s suffix' {
        It '-s strips matching suffix' {
            basename -s '.txt' '/home/user/file.txt' | Should -Be 'file'
        }

        It '-s leaves name without suffix unchanged' {
            basename -s '.txt' '/home/user/file.md' | Should -Be 'file.md'
        }

        It '-s does not strip when result would be empty' {
            basename -s '.txt' '.txt' | Should -Be '.txt'
        }

        It '-s strips only once' {
            basename -s '.txt' 'file.txt.txt' | Should -Be 'file.txt'
        }

        It '-s with -a applies to all arguments' {
            $result = @(basename -a -s '.log' '/a/x.log' '/b/y.log' '/c/z.txt')
            $result | Should -Be @('x', 'y', 'z.txt')
        }
    }

    Context 'Pipeline input' {
        It 'Accepts piped paths' {
            '/a/b/c.txt' | basename | Should -Be 'c.txt'
        }

        It 'Pipes multiple paths, first only without -a' {
            $paths = @('/a/one', '/b/two')
            $result = @($paths | basename)
            $result | Should -Be @('one')
        }

        It 'Pipes multiple paths with -a' {
            $paths = @('/a/one', '/b/two')
            $result = @($paths | basename -a)
            $result | Should -Be @('one', 'two')
        }

        It 'Pipeline with -s strips suffix' {
            '/a/file.txt' | basename -s '.txt' | Should -Be 'file'
        }
    }

    Context 'Error cases' {
        It 'No arguments writes an error and no output' {
            $result = basename -ErrorVariable ev
            $result | Should -BeNullOrEmpty
            $ev | Should -Not -BeNullOrEmpty
        }
    }
}
