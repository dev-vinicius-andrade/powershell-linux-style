BeforeAll {
    Import-Module "$PSScriptRoot/../../powershell-linux-style.psm1" -Force
}

Describe 'unalias' {
    AfterEach {
        unalias -a -ErrorAction SilentlyContinue
    }

    It 'removes a single alias' {
        alias probeRm='Get-Date'
        unalias probeRm
        $result = @(alias probeRm -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It 'removes multiple aliases in one call' {
        alias probeRm1='Get-Date'
        alias probeRm2='Get-Location'
        unalias probeRm1 probeRm2
        @(alias probeRm1 -ErrorAction SilentlyContinue).Count | Should -Be 0
        @(alias probeRm2 -ErrorAction SilentlyContinue).Count | Should -Be 0
    }

    It 'removes only the named alias and leaves others' {
        alias probeKeep='Get-Date'
        alias probeDrop='Get-Location'
        unalias probeDrop
        @(alias probeKeep) | Should -Be @('probeKeep=Get-Date')
        @(alias probeDrop -ErrorAction SilentlyContinue).Count | Should -Be 0
    }

    It 'removes all aliases with -a' {
        alias probeAll1='Get-Date'
        alias probeAll2='Get-Location'
        unalias -a
        @(alias).Count | Should -Be 0
    }

    It 'errors for an unknown name without throwing' {
        $result = @(unalias probeNope -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
        { unalias probeNope -ErrorAction Stop } | Should -Throw
    }

    It 'continues removing other names after an unknown one' {
        alias probeCont='Get-Date'
        unalias probeMissing probeCont -ErrorAction SilentlyContinue
        @(alias probeCont -ErrorAction SilentlyContinue).Count | Should -Be 0
    }

    It 'errors with no arguments' {
        $result = @(unalias -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
        { unalias -ErrorAction Stop } | Should -Throw
    }

    It 'ignores pipeline input' {
        alias probePipeRm='Get-Date'
        @('ignored' | unalias probePipeRm).Count | Should -Be 0
        @(alias probePipeRm -ErrorAction SilentlyContinue).Count | Should -Be 0
    }

    It 'removes the native alias for single-word values' {
        alias probeNativeRm='Get-Date'
        Get-Command probeNativeRm -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        unalias probeNativeRm
        Get-Command probeNativeRm -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }

    It 'is a no-op with -a when no aliases exist' {
        $result = @(unalias -a -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }
}
