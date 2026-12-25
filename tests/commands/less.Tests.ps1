BeforeAll {
    . $PSScriptRoot/../../src/commands/less.ps1
}

Describe 'less' {
    BeforeEach {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) ("less-test-" + [guid]::NewGuid().ToString('N'))
        New-Item -Path $testDir -ItemType Directory -Force | Out-Null
        Push-Location $testDir
        'alpha line' | Set-Content a.txt
        'beta line' | Set-Content b.txt
    }
    AfterEach {
        Pop-Location
        Remove-Item $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'pipes pipeline string content through native less to stdout' {
        $output = 'hello pager' | less
        ($output -join "`n") | Should -Match 'hello pager'
    }

    It 'pages a file given by path argument' {
        $output = less ./a.txt
        ($output -join "`n") | Should -Match 'alpha line'
    }

    It 'pages multiple file paths' {
        $output = less ./a.txt ./b.txt
        $joined = $output -join "`n"
        $joined | Should -Match 'alpha line'
        $joined | Should -Match 'beta line'
    }

    It 'delegates flags to the native binary command line' {
        $fake = Join-Path $testDir 'fake-less.ps1'
        Set-Content $fake 'param() $args -join " "'
        Mock Get-Command { [pscustomobject]@{ Source = $fake; CommandType = 'Application'; Name = 'fake-less' } } -ParameterFilter { $Name -eq 'less' }
        $output = 'x' | less -N -i
        $joined = ($output -join "`n")
        $joined | Should -Match '-N'
        $joined | Should -Match '-i'
    }

    It 'falls back to Invoke-BuiltinPager via Out-Host when native less is missing' {
        Mock Get-Command { $null } -ParameterFilter { $Name -eq 'less' }
        Mock Out-Host -ParameterFilter { $Paging -eq $true }
        'fallback line' | less
        Should -Invoke Out-Host -ParameterFilter { $InputObject -match 'fallback line' } -Times 1 -Exactly
    }

    It '-LineNumbers delegation passes -N on the command line' {
        $fake = Join-Path $testDir 'fake-less.ps1'
        Set-Content $fake 'param() $args -join " "'
        Mock Get-Command { [pscustomobject]@{ Source = $fake; CommandType = 'Application'; Name = 'fake-less' } } -ParameterFilter { $Name -eq 'less' }
        $output = 'y' | less -N
        ($output -join "`n") | Should -Match '-N'
    }

    It 'empty input produces no output and returns' {
        $output = @() | less
        $output | Should -BeNullOrEmpty
    }

    It 'returns the paged content on the pipeline when using the builtin pager fallback' {
        Mock Get-Command { $null } -ParameterFilter { $Name -eq 'less' }
        Mock Out-Host -ParameterFilter { $Paging -eq $true }
        $result = 'text' | less
        $result | Should -Be 'text' -Because 'fallback returns lines so scripted capture works without a native less'
    }
}
