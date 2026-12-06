BeforeAll {
    $commandPath = Join-Path $PSScriptRoot '../../src/commands/env.ps1'
    . $commandPath
}

Describe 'env' {
    Context 'Default behavior' {
        It 'Lists all environment variables as KEY=VALUE' {
            $result = @(env)
            $result.Count | Should -BeGreaterThan 0
        }

        It 'Output format matches KEY=VALUE pattern' {
            $result = @(env)
            foreach ($line in $result) {
                $line | Should -Match '^[^=]+='
            }
        }

        It 'Returns all vars when no args given' {
            $result = @(env)
            $envCount = (Get-ChildItem Env:).Count
            $result.Count | Should -Be $envCount
        }

        It 'Pipeline output is strings' {
            $result = env | Select-Object -First 1
            $result | Should -BeOfType [string]
        }
    }

    Context 'Setting variables with KEY=VALUE arguments' {
        It 'Sets a variable with KEY=VALUE argument' {
            $testVarName = "ENV_TEST_VAR_$(Get-Random)"
            try {
                $result = @(env "$testVarName=testvalue123")
                $match = $result | Where-Object { $_ -match "^$testVarName=testvalue123$" }
                $match | Should -Not -BeNullOrEmpty
            } finally {
                Remove-Item "Env:\$testVarName" -ErrorAction SilentlyContinue
            }
        }

        It 'Multiple KEY=VALUE arguments work' {
            $var1 = "ENV_MULTI_A_$(Get-Random)"
            $var2 = "ENV_MULTI_B_$(Get-Random)"
            try {
                $result = @(env "$var1=alpha" "$var2=beta")
                $matchA = $result | Where-Object { $_ -match "^$var1=alpha$" }
                $matchB = $result | Where-Object { $_ -match "^$var2=beta$" }
                $matchA | Should -Not -BeNullOrEmpty
                $matchB | Should -Not -BeNullOrEmpty
            } finally {
                Remove-Item "Env:\$var1" -ErrorAction SilentlyContinue
                Remove-Item "Env:\$var2" -ErrorAction SilentlyContinue
            }
        }

        It 'Does not crash on special characters in values' {
            $testVarName = "ENV_SPECIAL_$(Get-Random)"
            try {
                $result = @(env "$testVarName=hello world!@#%^&*()")
                $match = $result | Where-Object { $_ -match "^$testVarName=" }
                $match | Should -Not -BeNullOrEmpty
            } finally {
                Remove-Item "Env:\$testVarName" -ErrorAction SilentlyContinue
            }
        }
    }

    Context 'Unset flag (-u)' {
        It '-u removes/unsets a variable' {
            $testVarName = "ENV_UNSET_$(Get-Random)"
            Set-Item -Path "Env:\$testVarName" -Value 'toremove' -Force
            try {
                # Verify it exists first
                Test-Path "Env:\$testVarName" | Should -BeTrue

                $result = @(env -u $testVarName)

                # Variable should be removed
                Test-Path "Env:\$testVarName" | Should -BeFalse

                # Output should still contain other variables
                $result.Count | Should -BeGreaterThan 0
            } finally {
                Remove-Item "Env:\$testVarName" -ErrorAction SilentlyContinue
            }
        }
    }

    Context 'Ignore environment flag (-i)' {
        It 'Handles empty environment gracefully with -i' {
            $result = @(env -i)
            $result.Count | Should -Be 0
        }
    }

    Context 'Case sensitivity' {
        It 'Variable names are case-insensitive on Windows' {
            if ($IsLinux -or $IsMacOS) {
                Set-ItResult -Skipped -Because 'Case sensitivity test only applies to Windows'
                return
            }
            $testVarName = "ENV_CASE_$(Get-Random)"
            try {
                env "$testVarName=casetest" | Out-Null
                $lower = $testVarName.ToLower()
                $upper = $testVarName.ToUpper()
                # On Windows, both cases should resolve to the same variable
                $valLower = [System.Environment]::GetEnvironmentVariable($lower)
                $valUpper = [System.Environment]::GetEnvironmentVariable($upper)
                $valLower | Should -Be $valUpper
            } finally {
                Remove-Item "Env:\$testVarName" -ErrorAction SilentlyContinue
            }
        }
    }
}