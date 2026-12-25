function unalias {
    <#
    .SYNOPSIS
        Linux-style unalias for PowerShell.
    .DESCRIPTION
        Removes aliases defined through the alias command. With -a,
        removes all such aliases. Each missing name reports an error
        and removal of the remaining names continues. Pipeline input
        is ignored.
    .PARAMETER Names
        Positional arguments: alias names to remove.
    .PARAMETER All
        Remove all aliases. Alias: -a
    .EXAMPLE
        unalias ll
    .EXAMPLE
        unalias -a
    .EXAMPLE
        unalias ll gg
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Names,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('a')]
        [switch]$All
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

        if ($All) {
            foreach ($key in @($store.Keys)) {
                Remove-Alias -Name $key -Scope Global -Force -ErrorAction SilentlyContinue
            }
            $store.Clear()
            return
        }

        if (-not $Names -or $Names.Count -eq 0) {
            Write-Error 'unalias: usage: unalias [-a] name [name ...]'
            return
        }

        foreach ($arg in $Names) {
            if ($null -eq $arg) { continue }
            $name = [string]$arg
            $foundKey = $null
            foreach ($key in @($store.Keys)) {
                if ($key -eq $name) { $foundKey = $key; break }
            }
            if ($null -eq $foundKey) {
                Write-Error "unalias: ``$name': not found"
                continue
            }
            $store.Remove($foundKey)
            Remove-Alias -Name $foundKey -Scope Global -Force -ErrorAction SilentlyContinue
        }
    }
}
