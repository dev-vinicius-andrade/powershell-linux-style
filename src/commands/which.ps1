function which {
    <#
    .SYNOPSIS
        Linux-style which for PowerShell.
    .DESCRIPTION
        Wraps Get-Command with GNU which flag names.
        Outputs the full path/source of commands by default.
    .EXAMPLE
        which pwsh
    .EXAMPLE
        which -a ls
    .EXAMPLE
        which -s nonexistent && echo found
    .EXAMPLE
        which -v Get-ChildItem
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline, ValueFromRemainingArguments)]
        [string[]]$Name,

        [Alias('a')]
        [switch]$All,

        [Alias('s')]
        [switch]$Silent,

        [Alias('v')]
        [switch]$VerboseOutput
    )

    begin {
        $script:foundAny = $false
    }

    process {
        if (-not $Name) {
            return
        }

        foreach ($cmdName in $Name) {
            if ([string]::IsNullOrWhiteSpace($cmdName)) {
                continue
            }

            $commands = @(Get-Command -Name $cmdName -ErrorAction SilentlyContinue -All:$All)

            if ($commands.Count -eq 0) {
                if (-not $Silent) {
                    # GNU which prints nothing for missing commands (no error)
                }
                continue
            }

            $script:foundAny = $true

            if ($Silent) {
                # Suppress all output; we only care about exit status
                continue
            }

            # If not -All, only show first match (GNU which default behavior)
            if (-not $All) {
                $commands = @($commands[0])
            }

            foreach ($cmd in $commands) {
                if ($VerboseOutput) {
                    # Verbose: show type and source like GNU which -v
                    $typeLabel = switch ($cmd.CommandType) {
                        'Application' { 'application' }
                        'Cmdlet'      { 'cmdlet' }
                        'Function'    { 'function' }
                        'Alias'       { 'alias' }
                        'Script'      { 'script' }
                        'ExternalScript' { 'external script' }
                        default       { $cmd.CommandType.ToString().ToLower() }
                    }

                    $source = if ($cmd.Source) { $cmd.Source } else { $cmd.Name }
                    "$cmdName is $($typeLabel): $source"
                } else {
                    # Default: just the path/source
                    if ($cmd.Source) {
                        $cmd.Source
                    } else {
                        $cmd.Name
                    }
                }
            }
        }
    }

    end {
        if ($Silent) {
            # Set LASTEXITCODE for shell compatibility
            if ($script:foundAny) {
                $global:LASTEXITCODE = 0
                return $true
            } else {
                $global:LASTEXITCODE = 1
                return $false
            }
        }
    }
}