BeforeAll {
    $commandPath = Join-Path $PSScriptRoot '../../src/commands/echo.ps1'
    . $commandPath

    # Capture [Console]::Out (used by -n) in-process via a StringWriter,
    # so the absence of a trailing newline can be checked exactly.
    function Get-EchoConsoleOutput {
        param([scriptblock]$Script)
        $writer = [System.IO.StringWriter]::new()
        $original = [Console]::Out
        [Console]::SetOut($writer)
        try {
            & $Script | Out-Null
        } finally {
            [Console]::SetOut($original)
        }
        return $writer.ToString()
    }
}

Describe 'echo' {
    BeforeEach {
        # Alias removal in BeforeAll does not propagate into Pester's
        # per-It child scopes; remove it here so the function wins.
        Remove-Item -Path 'Alias:echo' -Force -ErrorAction SilentlyContinue
    }

    Context 'Basic output' {
        It 'Prints a single argument' {
            @(echo hello) | Should -Be @('hello')
        }

        It 'Joins multiple arguments with single spaces' {
            @(echo hello world foo) | Should -Be @('hello world foo')
        }

        It 'Prints an empty line when called with no arguments' {
            $result = @(echo)
            $result.Count | Should -Be 1
            $result[0] | Should -Be ''
        }

        It 'Prints an empty string argument as an empty line' {
            $result = @(echo '')
            $result.Count | Should -Be 1
            $result[0] | Should -Be ''
        }

        It 'Preserves special characters' {
            @(echo 'hello $world! * ? ; & | < > ( ) [ ] { } "x"') |
                Should -Be @('hello $world! * ? ; & | < > ( ) [ ] { } "x"')
        }

        It 'Leaves backslash escapes literal by default' {
            @(echo 'a\nb') | Should -Be @('a\nb')
        }
    }

    Context 'Pipeline input' {
        It 'Prints each piped string as-is' {
            $result = @('one', 'two', 'three') | echo
            $result | Should -Be @('one', 'two', 'three')
        }

        It 'Prints a single piped string' {
            @('hello') | echo | Should -Be 'hello'
        }
    }

    Context '-n flag' {
        It 'Suppresses the trailing newline' {
            $captured = Get-EchoConsoleOutput -Script { echo -n hello }
            $captured | Should -Be 'hello'
            $captured | Should -Not -Match "`n"
        }

        It 'Bundled -ne interprets escapes and suppresses the newline' {
            $captured = Get-EchoConsoleOutput -Script { echo -ne 'a\tb' }
            $captured | Should -Be "a`tb"
            $captured | Should -Not -Match "`n"
        }
    }

    Context '-e flag' {
        It 'Interprets \n as a newline' {
            @(echo -e 'a\nb') | Should -Be @("a`nb")
        }

        It 'Interprets \t as a tab' {
            @(echo -e 'a\tb') | Should -Be @("a`tb")
        }

        It 'Interprets \\ as a single backslash' {
            @(echo -e 'a\\b') | Should -Be @('a\b')
        }

        It 'Interprets \r as a carriage return' {
            @(echo -e 'a\rb') | Should -Be @("a`rb")
        }

        It 'Leaves unknown escapes as-is' {
            @(echo -e 'a\xb') | Should -Be @('a\xb')
        }
    }

    Context '-E flag' {
        It 'Leaves \n literal' {
            @(echo -E 'a\nb') | Should -Be @('a\nb')
        }

        It 'Leaves \t literal' {
            @(echo -E 'a\tb') | Should -Be @('a\tb')
        }

        It 'Overrides a preceding -e' {
            @(echo -e -E 'a\nb') | Should -Be @('a\nb')
        }
    }

    Context 'Flag placement' {
        It 'Treats -n after the first operand as literal text' {
            @(echo hello -n) | Should -Be @('hello -n')
        }

        It 'Prints an operand after --' {
            # PowerShell strips -- before $args, so this proves -- is
            # accepted and following operands print literally.
            @(echo -- hello) | Should -Be @('hello')
        }
    }
}
