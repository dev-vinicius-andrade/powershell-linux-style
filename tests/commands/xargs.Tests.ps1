BeforeAll {
    . "$PSScriptRoot/../../src/commands/echo.ps1"
    . "$PSScriptRoot/../../src/commands/xargs.ps1"
    # Promote echo to global scope so Invoke-Expression inside xargs
    # resolves the function, not the built-in alias.
    Set-Item -Path 'function:global:echo' -Value (Get-Command echo -CommandType Function).Definition
    Remove-Item -Path 'Alias:echo' -Force -ErrorAction SilentlyContinue
}

Describe 'xargs' {
    BeforeEach {
        # Alias removal in BeforeAll does not propagate into Pester's
        # per-It child scopes; remove it here so the echo function wins.
        Remove-Item -Path 'Alias:echo' -Force -ErrorAction SilentlyContinue
    }

    Context 'Basic usage' {
        It 'appends pipeline items to the default echo command' {
            $result = @('a', 'b' | xargs)
            $result | Should -Be @('a b')
        }

        It 'appends pipeline items to an explicit command' {
            $result = @('a', 'b' | xargs echo)
            $result | Should -Be @('a b')
        }

        It 'splits a whitespace-separated line into items' {
            $result = @('a b c' | xargs echo)
            $result | Should -Be @('a b c')
        }

        It 'runs the command once with no arguments on empty input' {
            $result = @(xargs echo)
            $result.Count | Should -Be 1
            $result[0] | Should -Be ''
        }

        It 'runs the command once with no arguments on blank input' {
            $result = @('   ' | xargs echo)
            $result.Count | Should -Be 1
            $result[0] | Should -Be ''
        }
    }

    Context '-n' {
        It 'limits items per invocation' {
            $result = @('a', 'b', 'c', 'd', 'e' | xargs -n 2 echo)
            $result | Should -Be @('a b', 'c d', 'e')
        }

        It 'accepts an attached value -n2' {
            $result = @('a', 'b', 'c' | xargs -n2 echo)
            $result | Should -Be @('a b', 'c')
        }

        It 'errors on a negative -n' {
            $result = @('a' | xargs -n -1 echo -ErrorAction SilentlyContinue)
            $result | Should -BeNullOrEmpty
        }
    }

    Context '-I' {
        It 'replaces the replacement string in the template' {
            $result = @('a', 'b' | xargs -I '{}' echo 'item: {}')
            $result | Should -Be @('item: a', 'item: b')
        }

        It 'accepts the attached -I{} form' {
            $result = @('a', 'b' | xargs -I{} echo 'item: {}')
            $result | Should -Be @('item: a', 'item: b')
        }

        It 'replaces every occurrence in the template' {
            $result = @('x' | xargs -I '{}' echo '{}-{}')
            $result | Should -Be @('x-x')
        }

        It 'runs nothing on empty input' {
            $result = @('   ' | xargs -I '{}' echo 'item: {}')
            $result | Should -BeNullOrEmpty
        }
    }

    Context '-0' {
        It 'splits on NUL instead of whitespace' {
            $result = @('a b' + "`0" + 'c d' | xargs -0 echo)
            $result | Should -Be @('a b c d')
        }

        It 'keeps spaces inside null-delimited items' {
            $result = @('a b' + "`0" + 'c' | xargs -0 -n 1 echo)
            $result | Should -Be @('a b', 'c')
        }
    }

    Context '-d' {
        It 'splits on a custom delimiter' {
            $result = @('x,y,z' | xargs -d ',' echo)
            $result | Should -Be @('x y z')
        }

        It 'accepts an attached delimiter -d,' {
            $result = @('x,y' | xargs -d',' echo)
            $result | Should -Be @('x y')
        }

        It 'interprets \n in the delimiter' {
            $result = @('a' + "`n" + 'b' | xargs -d '\n' echo)
            $result | Should -Be @('a b')
        }
    }

    Context '-t' {
        It 'echoes each command line to stderr before running' {
            $result = @('a', 'b' | xargs -t echo 2>&1)
            ($result -join "`n") | Should -Match 'echo a b'
            ($result -join "`n") | Should -Match '(?m)^a b$'
        }
    }

    Context '-p' {
        It 'warns that prompting is unsupported and still runs' {
            $result = @('a' | xargs -p echo 3>&1)
            ($result -join "`n") | Should -Match 'not supported'
            ($result -join "`n") | Should -Match '(?m)^a$'
        }
    }

    Context 'Quoting' {
        It 'keeps quoted phrases as single items' {
            $result = @('a "b c" d' | xargs -n 1 echo)
            $result | Should -Be @('a', 'b c', 'd')
        }

        It 'keeps single-quoted phrases as single items' {
            $result = @("a 'b c' d" | xargs -n 1 echo)
            $result | Should -Be @('a', 'b c', 'd')
        }
    }
}
