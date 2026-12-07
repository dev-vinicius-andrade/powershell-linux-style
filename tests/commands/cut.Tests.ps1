BeforeAll {
    $moduleRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$moduleRoot/src/commands/cut.ps1"
}

Describe 'cut' {
    Context 'Field extraction (-f)' {
        It '-f 1 extracts first field (tab-delimited)' {
            $input = "alpha`tbeta`tgamma"
            $result = $input | cut -f 1
            $result | Should -Be 'alpha'
        }

        It '-d , -f 2 extracts second CSV field' {
            $input = 'one,two,three'
            $result = $input | cut -d ',' -f 2
            $result | Should -Be 'two'
        }

        It '-f 1,3 extracts multiple fields' {
            $input = "a`tb`tc`td"
            $result = $input | cut -f '1,3'
            $result | Should -Be "a`tc"
        }

        It '-f 1-3 extracts field range' {
            $input = "a`tb`tc`td`te"
            $result = $input | cut -f '1-3'
            $result | Should -Be "a`tb`tc"
        }

        It 'Default delimiter is tab' {
            $input = "first`tsecond`tthird"
            $result = $input | cut -f 2
            $result | Should -Be 'second'
        }

        It '-f 1,3 binds unquoted comma lists (string[] parameter)' {
            $input = "a`tb`tc`td"
            $result = $input | cut -f 1,3
            $result | Should -Be "a`tc"
        }
    }

    Context 'Character extraction (-c)' {
        It '-c 1-5 extracts character range' {
            $input = 'hello world'
            $result = $input | cut -c '1-5'
            $result | Should -Be 'hello'
        }

        It '-c 1,3,5 extracts specific characters' {
            $input = 'abcde'
            $result = $input | cut -c '1,3,5'
            $result | Should -Be 'ace'
        }
    }

    Context 'OnlyDelimited (-s)' {
        It '-s skips lines without delimiter' {
            $lines = @("no-tab-here", "has`ttab", "also-no-tab")
            $result = $lines | cut -s -f 1
            $result | Should -HaveCount 1
            $result | Should -Be 'has'
        }
    }

    Context 'Pipeline input' {
        It 'Pipeline string input works' {
            $result = "x`ty`tz" | cut -f 2
            $result | Should -Be 'y'
        }

        It 'Pipeline file path input works' {
            $tmpFile = [System.IO.Path]::GetTempFileName()
            try {
                Set-Content -Path $tmpFile -Value "col1`tcol2`tcol3"
                $result = Get-Item $tmpFile | cut -f 3
                $result | Should -Be 'col3'
            } finally {
                Remove-Item $tmpFile -Force -ErrorAction SilentlyContinue
            }
        }
    }

    Context 'Edge cases' {
        It 'Empty input returns nothing' {
            $result = @() | cut -f 1
            $result | Should -BeNullOrEmpty
        }

        It 'Open-ended range 2- extracts from field 2 onward' {
            $input = "a`tb`tc`td"
            $result = $input | cut -f '2-'
            $result | Should -Be "b`tc`td"
        }
    }

    Context 'Module wrapper (bundled-flag parsing)' {
        It 'cut -d , -f 1,3 unquoted works through the loaded module' {
            Import-Module "$PSScriptRoot/../../powershell-linux-style.psd1" -Force
            $result = 'a,b,c' | cut -d ',' -f 1,3
            $result | Should -Be 'a,c'
        }
    }
}