function alias {
    <#
    .SYNOPSIS
        Linux-style alias for PowerShell.
    .DESCRIPTION
        Defines, queries, or lists aliases. With no arguments, lists all
        aliases defined through this command as 'name=value' strings.
        'alias name' shows one alias; 'alias name=value' defines it.
        Multiple definitions and queries may be given in one call.
        With -p, behaves like listing (same as no arguments when no names
        are given). Pipeline input is ignored.
        Single-word values also create a native PowerShell alias so the
        name can be invoked directly; multi-word values are stored and
        reported by alias/unalias (PowerShell aliases hold one command).
    .PARAMETER Names
        Positional arguments: 'name' to query, or 'name=value' to define.
    .PARAMETER Print
        List aliases (same as no arguments). Alias: -p
    .EXAMPLE
        alias
    .EXAMPLE
        alias ll='Get-ChildItem -Force'
    .EXAMPLE
        alias ll
    .EXAMPLE
        alias -p
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Names,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('p')]
        [switch]$Print
    )

    process {
        # Pipeline input is ignored by design.
        $null = $InputObject
    }

    end {
        if (-not $script:PLS_AliasStore) {
            $script:PLS_AliasStore = [ordered]@{}
        }
        $store = $script:PLS_AliasStore

        # No positional arguments: list all (also for -p).
        if (-not $Names -or $Names.Count -eq 0) {
            foreach ($key in @($store.Keys)) {
                Write-Output "$key=$($store[$key])"
            }
            return
        }

        foreach ($arg in $Names) {
            if ($null -eq $arg) { continue }
            $arg = [string]$arg

            if ($arg -match '^([^=]+)=(.*)$' -and $Matches[1] -notmatch '\s') {
                $name = $Matches[1]
                $value = $Matches[2]
                if ([string]::IsNullOrWhiteSpace($name)) {
                    Write-Error "alias: ``$name': invalid alias name"
                    continue
                }
                $store[$name] = $value
                # Single-word values can be a real native alias.
                if ($value -and $value -notmatch '\s') {
                    Set-Alias -Name $name -Value $value -Scope Global -Force -ErrorAction SilentlyContinue
                } else {
                    Remove-Alias -Name $name -Scope Global -Force -ErrorAction SilentlyContinue
                }
            } elseif ($arg -match '=') {
                # e.g. '=value' or 'bad name=value' handled above; empty name.
                Write-Error "alias: ``$arg': invalid alias name"
            } else {
                # Query one name.
                $foundKey = $null
                foreach ($key in @($store.Keys)) {
                    if ($key -eq $arg) { $foundKey = $key; break }
                }
                if ($null -ne $foundKey) {
                    Write-Output "$foundKey=$($store[$foundKey])"
                } else {
                    Write-Error "alias: ``$arg': not found"
                }
            }
        }
    }
}

# Aliases take precedence over functions, so the built-in `alias` alias
# (Get-Alias) would shadow this function. Remove it once defined.
Remove-Item -Path 'Alias:alias' -Force -ErrorAction SilentlyContinue
