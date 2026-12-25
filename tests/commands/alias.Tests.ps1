BeforeAll {
    Import-Module "$PSScriptRoot/../../powershell-linux-style.psm1" -Force
}

Describe 'alias' {
    AfterEach {
        unalias -a -ErrorAction SilentlyContinue
    }

    It 'defines and shows a single alias' {
        alias probeOne='Get-Date'
        @(alias probeOne) | Should -Be @('probeOne=Get-Date')
    }

    It 'defines multiple aliases in one call' {
        alias probeA='Get-Date', probeB='Get-Location'
        @(alias probeA) | Should -Be @('probeA=Get-Date')
        @(alias probeB) | Should -Be @('probeB=Get-Location')
    }

    It 'lists all aliases with no arguments' {
        alias probeList1='Get-Date'
        alias probeList2='Get-Location'
        $result = @(alias)
        $result | Should -Contain 'probeList1=Get-Date'
        $result | Should -Contain 'probeList2=Get-Location'
    }

    It 'lists all aliases with -p' {
        alias probePrint='Get-Date'
        $result = @(alias -p)
        $result | Should -Contain 'probePrint=Get-Date'
    }

    It '-p shows only the named alias' {
        alias probeP1='Get-Date'
        alias probeP2='Get-Location'
        @(alias -p probeP1) | Should -Be @('probeP1=Get-Date')
    }

    It 'errors and prints nothing for an unknown name' {
        $result = @(alias probeMissing -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
        { alias probeMissing -ErrorAction Stop } | Should -Throw
    }

    It 'overwrites an existing alias' {
        alias probeOver='Get-Date'
        alias probeOver='Get-Location'
        @(alias probeOver) | Should -Be @('probeOver=Get-Location')
    }

    It 'stores multi-word values verbatim' {
        alias probeMulti='Get-ChildItem -Force'
        @(alias probeMulti) | Should -Be @('probeMulti=Get-ChildItem -Force')
    }

    It 'creates a native alias for single-word values' {
        alias probeNative='Get-Date'
        $cmd = Get-Command probeNative -ErrorAction SilentlyContinue
        $cmd.CommandType | Should -Be 'Alias'
        $cmd.Definition | Should -Be 'Get-Date'
    }

    It 'ignores pipeline input when defining' {
        @('ignored' | alias probePipe='Get-Date').Count | Should -Be 0
        @(alias probePipe) | Should -Be @('probePipe=Get-Date')
    }

    It 'ignores pipeline input when listing' {
        alias probePipeList='Get-Date'
        $result = @('ignored' | alias)
        $result | Should -Contain 'probePipeList=Get-Date'
    }

    It 'errors on an empty alias name' {
        $result = @(alias '=Get-Date' -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
        { alias '=Get-Date' -ErrorAction Stop } | Should -Throw
    }
}
