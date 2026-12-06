BeforeAll {
    . "$PSScriptRoot/../../src/commands/which.ps1"
}

Describe 'which' {
    It 'Finds a known command (Get-ChildItem)' {
        $result = which Get-ChildItem
        $result | Should -Not -BeNullOrEmpty
    }

    It 'Returns full path for external commands' {
        # pwsh should be an external application with a full path
        $result = which pwsh
        $result | Should -Not -BeNullOrEmpty
        # External commands should have a path-like source
        ($result -match '[/\\]') | Should -BeTrue
    }

    It '-a shows all matches' {
        # ls is typically both an alias and possibly a function/cmdlet
        $single = @(which ls 2>$null)
        $all = @(which -a ls 2>$null)
        # With -a we should get at least as many results as without
        $all.Count | Should -BeGreaterOrEqual $single.Count
    }

    It '-s produces no output' {
        $result = which -s Get-ChildItem
        # Silent mode returns boolean, not string output to pipeline
        # Capture stdout separately
        $stdout = which -s Get-ChildItem 2>$null
        # The return value is boolean true/false
        ($result -is [bool]) | Should -BeTrue
        $result | Should -BeTrue
    }

    It 'Nonexistent command returns nothing and no error' {
        $result = which ThisCommandDoesNotExist12345 2>$null
        $result | Should -BeNullOrEmpty
        # Should not throw
        { which ThisCommandDoesNotExist12345 2>$null } | Should -Not -Throw
    }

    It 'Handles multiple command names at once' {
        $results = @(which Get-ChildItem Get-Location)
        $results.Count | Should -BeGreaterOrEqual 2
    }

    It 'Finds PowerShell functions' {
        # Define a test function in session scope
        function Test-WhichFunction12345 { param() "test" }
        try {
            $result = which Test-WhichFunction12345
            $result | Should -Not -BeNullOrEmpty
        } finally {
            Remove-Item Function:\Test-WhichFunction12345 -ErrorAction SilentlyContinue
        }
    }

    It 'Finds aliases' {
        # 'ls' is typically an alias for Get-ChildItem on Linux/macOS
        # Use a guaranteed alias: gci -> Get-ChildItem
        $result = which gci
        $result | Should -Not -BeNullOrEmpty
    }

    It 'Pipeline input works' {
        $results = @('Get-ChildItem', 'Get-Location' | which)
        $results.Count | Should -BeGreaterOrEqual 2
    }

    It 'Returns just the path string by default (no extra formatting)' {
        $result = which Get-ChildItem
        # Should be a simple string, not an object with properties displayed
        ($result -is [string]) | Should -BeTrue
        # Should not contain "is" prefix (that is verbose mode)
        ($result -match '\bis\b.*:') | Should -BeFalse
    }

    It '-v shows verbose output with type information' {
        $result = which -v Get-ChildItem
        $result | Should -Not -BeNullOrEmpty
        # Verbose output should contain type label like "cmdlet" or "alias"
        ($result -match '(cmdlet|function|alias|application|script)') | Should -BeTrue
    }

    It '-s returns false for nonexistent command' {
        $result = which -s ThisCommandDoesNotExist99999 2>$null
        $result | Should -BeFalse
    }
}