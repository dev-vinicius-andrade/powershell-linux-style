function env {
    <#
    .SYNOPSIS
        Linux-style env for PowerShell.
    .DESCRIPTION
        Wraps Get-ChildItem Env: with GNU env flag names.
        Outputs environment variables as KEY=VALUE pairs by default.
        Supports setting and unsetting variables with positional args and flags.
    .EXAMPLE
        env
    .EXAMPLE
        env -u TEMP
    .EXAMPLE
        env -i
    .EXAMPLE
        env MYVAR=hello OTHER=world
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Variables,

        [Alias('u')]
        [string]$Unset,

        [Alias('i')]
        [switch]$IgnoreEnvironment
    )

    process {
        # Handle -i / -IgnoreEnvironment: start with empty environment
        if ($IgnoreEnvironment) {
            # Output nothing when ignoring environment (like GNU env -i with no command)
            return
        }

        # Handle -u / -Unset: remove variable from environment
        if ($PSBoundParameters.ContainsKey('Unset') -and $Unset) {
            $envPath = "Env:\$Unset"
            if (Test-Path -LiteralPath $envPath) {
                Remove-Item -LiteralPath $envPath -Force -ErrorAction SilentlyContinue
            }
            # After unsetting, output remaining variables
            $envVars = @(Get-ChildItem Env: -ErrorAction SilentlyContinue)
            foreach ($var in $envVars) {
                "$($var.Name)=$($var.Value)"
            }
            return
        }

        # Handle positional KEY=VALUE arguments
        if ($Variables -and $Variables.Count -gt 0) {
            $hasKeyValuePairs = $false
            foreach ($arg in $Variables) {
                if ($arg -match '^([^=]+)=(.*)$') {
                    $hasKeyValuePairs = $true
                    $key = $Matches[1]
                    $value = $Matches[2]
                    Set-Item -Path "Env:\$key" -Value $value -Force -ErrorAction SilentlyContinue
                }
            }

            if ($hasKeyValuePairs) {
                # Output all environment variables after setting the new ones
                $envVars = @(Get-ChildItem Env: -ErrorAction SilentlyContinue)
                foreach ($var in $envVars) {
                    "$($var.Name)=$($var.Value)"
                }
                return
            }
        }

        # Default: list all environment variables as KEY=VALUE
        $envVars = @(Get-ChildItem Env: -ErrorAction SilentlyContinue)
        foreach ($var in $envVars) {
            "$($var.Name)=$($var.Value)"
        }
    }
}