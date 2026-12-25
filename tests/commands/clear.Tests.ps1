BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/clear.ps1"
}

Describe 'clear' {
    It 'Runs without error' {
        { clear } | Should -Not -Throw
    }

    It '-x runs without error' {
        { clear -x } | Should -Not -Throw
    }

    It '-T is accepted' {
        { clear -T xterm } | Should -Not -Throw
    }

    It 'Produces no output' {
        $output = @(clear)
        $output.Count | Should -Be 0
    }

    It 'Returns nothing' {
        $result = clear
        $result | Should -BeNullOrEmpty
    }

    It 'Ignores pipeline input' {
        { 'hello' | clear } | Should -Not -Throw
        $output = @('a', 'b', 'c' | clear)
        $output.Count | Should -Be 0
    }

    It 'Does not throw in a non-interactive host' {
        # Pester runs under pwsh -NoProfile -Command (no interactive console).
        { clear } | Should -Not -Throw
        { clear -x } | Should -Not -Throw
        { clear -T vt100 } | Should -Not -Throw
    }

    It '-x warns that scrollback clearing is unsupported' {
        clear -x -WarningVariable warnings -WarningAction SilentlyContinue
        $warnings | Should -Not -BeNullOrEmpty
        ($warnings -join ' ') | Should -Match 'scrollback'
    }

    It '-T warns that the terminal type is ignored' {
        clear -T xterm -WarningVariable warnings -WarningAction SilentlyContinue
        $warnings | Should -Not -BeNullOrEmpty
        ($warnings -join ' ') | Should -Match 'ignored'
    }

    It 'Accepts -x and -T together' {
        { clear -x -T xterm-256color } | Should -Not -Throw
        $output = @(clear -x -T xterm-256color)
        $output.Count | Should -Be 0
    }
}
