BeforeAll {
    Import-Module "$PSScriptRoot/../../powershell-linux-style.psd1" -Force
}

Describe 'mlc' {
    Context 'pipeline input' {
        It 'executes single-line pipeline input' {
            $result = "Write-Output 42" | mlc
            $result | Should -Be 42
        }

        It 'executes multi-line pipeline input sequentially' {
            $input = "Write-Output 'a'`nWrite-Output 'b'"
            $result = $input | mlc
            $result | Should -Be @('a', 'b')
        }

        It 'handles empty pipeline input without error' {
            { "" | mlc } | Should -Not -Throw
        }
    }

    Context 'basic execution' {
        It 'executes commands that produce output' {
            $result = "1 + 2" | mlc
            $result | Should -Be 3
        }

        It 'preserves output order across multiple lines' {
            $input = "'first'`n'second'`n'third'"
            $result = $input | mlc
            $result | Should -Be @('first', 'second', 'third')
        }

        It 'handles blank lines in pipeline input' {
            $input = "'a'`n`n'b'"
            $result = $input | mlc
            $result | Should -Be @('a', '', 'b')
        }
    }

    Context 'error handling' {
        It 'writes errors to stderr for invalid expressions' {
            $errOutput = $null
            $result = "throw 'test error'" | mlc 2>&1
            $result.Exception.Message | Should -Be 'test error'
        }

        It 'continues after non-terminating errors' {
            $input = "Write-Error 'warn' -ErrorAction Continue`nWrite-Output 'ok'"
            $result = $input | mlc 2>$null
            $result | Should -Be 'ok'
        }
    }
}