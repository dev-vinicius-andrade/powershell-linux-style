BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/history.ps1"
}

Describe 'history' {
    BeforeEach {
        $script:HistoryOverride = $null
        Mock Get-History {
            @(
                [pscustomobject]@{ Id = 1; CommandLine = 'Get-ChildItem' }
                [pscustomobject]@{ Id = 2; CommandLine = 'Get-Process' }
                [pscustomobject]@{ Id = 3; CommandLine = 'Get-ChildItem -Path C:\' }
                [pscustomobject]@{ Id = 4; CommandLine = 'Set-Location D:\' }
            )
        }
    }

    AfterEach {
        $script:HistoryOverride = $null
    }

    It 'lists all entries numbered' {
        @(history) | Should -Be @(
            ' 1 Get-ChildItem',
            ' 2 Get-Process',
            ' 3 Get-ChildItem -Path C:\',
            ' 4 Set-Location D:\'
        )
    }

    It 'shows only the last N entries with a positional count' {
        @(history 2) | Should -Be @(
            ' 3 Get-ChildItem -Path C:\',
            ' 4 Set-Location D:\'
        )
    }

    It 'shows all entries when count exceeds history size' {
        @(history 99).Count | Should -Be 4
    }

    It 'errors on a non-numeric positional argument' {
        $result = @(history 'abc' -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
        { history 'abc' -ErrorAction Stop } | Should -Throw
    }

    It 'filters with -p (case-insensitive substring)' {
        @(history -p 'get-child') | Should -Be @(
            ' 1 Get-ChildItem',
            ' 3 Get-ChildItem -Path C:\'
        )
    }

    It 'prints nothing when -p matches nothing' {
        @(history -p 'zzz-no-match').Count | Should -Be 0
    }

    It 'errors when -p has no argument' {
        { history -p -ErrorAction Stop } | Should -Throw
    }

    It '-c clears history and prints nothing' {
        Mock Clear-History { }
        $result = @(history -c)
        $result.Count | Should -Be 0
        Should -Invoke Clear-History -Times 1 -Exactly
    }

    It '-d deletes the entry by number' {
        $result = @(history -d 2)
        $result.Count | Should -Be 0
        @(history) | Should -Be @(
            ' 1 Get-ChildItem',
            ' 2 Get-ChildItem -Path C:\',
            ' 3 Set-Location D:\'
        )
    }

    It '-d errors when offset is out of range' {
        $result = @(history -d 99 -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
        { history -d 99 -ErrorAction Stop } | Should -Throw
    }

    It '-d errors on offset 0' {
        $result = @(history -d 0 -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It '-w writes current history to a file' {
        $file = Join-Path ([System.IO.Path]::GetTempPath()) "history-w-$(New-Guid).txt"
        try {
            $result = @(history -w $file)
            $result.Count | Should -Be 0
            @(Get-Content -LiteralPath $file) | Should -Be @(
                'Get-ChildItem',
                'Get-Process',
                'Get-ChildItem -Path C:\',
                'Set-Location D:\'
            )
        } finally {
            Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
        }
    }

    It '-a appends current history to an existing file' {
        $file = Join-Path ([System.IO.Path]::GetTempPath()) "history-a-$(New-Guid).txt"
        try {
            Set-Content -LiteralPath $file -Value 'pre-existing'
            $result = @(history -a $file)
            $result.Count | Should -Be 0
            @(Get-Content -LiteralPath $file) | Should -Be @(
                'pre-existing',
                'Get-ChildItem',
                'Get-Process',
                'Get-ChildItem -Path C:\',
                'Set-Location D:\'
            )
        } finally {
            Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
        }
    }

    It '-r reads history from a file for subsequent listings' {
        $file = Join-Path ([System.IO.Path]::GetTempPath()) "history-r-$(New-Guid).txt"
        try {
            Set-Content -LiteralPath $file -Value @('ls -la', 'grep foo bar')
            $result = @(history -r $file)
            $result.Count | Should -Be 0
            @(history) | Should -Be @(
                ' 1 ls -la',
                ' 2 grep foo bar'
            )
        } finally {
            Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
        }
    }

    It '-r errors on a missing file' {
        $missing = Join-Path ([System.IO.Path]::GetTempPath()) "history-missing-$(New-Guid).txt"
        $result = @(history -r $missing -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
        { history -r $missing -ErrorAction Stop } | Should -Throw
    }

    It 'ignores pipeline input' {
        $result = @('ignored', 'also-ignored' | history)
        $result.Count | Should -Be 4
        $result[0] | Should -Be ' 1 Get-ChildItem'
    }

    It 'errors on an unknown flag' {
        $result = @(history -z -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
        { history -z -ErrorAction Stop } | Should -Throw
    }
}
