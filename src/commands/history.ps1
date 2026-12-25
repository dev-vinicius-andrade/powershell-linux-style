function history {
    <#
    .SYNOPSIS
        Linux-style history for PowerShell.
    .DESCRIPTION
        Lists the current session history (Get-History) as numbered lines
        "  N  command", like bash history. An optional positional count
        shows only the last N entries.

        -c clears the session history. -a appends the current history to a
        file, -w writes (overwrites) it to a file, and -r reads history
        from a file into the current history list. Without a filename,
        -a/-r/-w use the PSReadLine history file
        ((Get-PSReadLineOption).HistorySavePath, falling back to
        ~/.powershell_history). -p prints only entries whose command
        contains the pattern (case-insensitive). -d deletes the entry
        with the given 1-based number.

        Pipeline input is accepted and ignored. Positional arguments are
        collected via ValueFromRemainingArguments: the first numeric one is
        the count, the next is the file for -a/-r/-w.
    .PARAMETER Clear
        Clear the session history. Alias: -c
    .PARAMETER Append
        Append current history to a file. Alias: -a
    .PARAMETER Read
        Read history from a file. Alias: -r
    .PARAMETER Write
        Write current history to a file. Alias: -w
    .PARAMETER Pattern
        Print only entries containing this pattern. Alias: -p
    .PARAMETER Delete
        Delete the entry with this 1-based number. Alias: -d
    .EXAMPLE
        history
    .EXAMPLE
        history 5
    .EXAMPLE
        history -p 'Get-'
    .EXAMPLE
        history -c
    .EXAMPLE
        history -w ~/.powershell_history
    .EXAMPLE
        history -r ~/.powershell_history
    .EXAMPLE
        history -d 3
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('c')]
        [switch]$Clear,

        [Alias('a')]
        [switch]$Append,

        [Alias('r')]
        [switch]$Read,

        [Alias('w')]
        [switch]$Write,

        [Alias('p')]
        [string]$Pattern,

        [Alias('d')]
        [int]$Delete,

        [Parameter(ValueFromRemainingArguments, Position = 0)]
        [string[]]$Rest
    )

    begin {
        $count = $null
        $file = $null
        $parseError = $null

        # Positional: first numeric token is the count; the next token is
        # the file for -a/-r/-w. A lone non-numeric token with a file flag
        # is the file; a lone numeric token is the count.
        $rest = @($Rest | Where-Object { $_ })
        if ($rest.Count -gt 2) {
            $parseError = "history: extra argument: '$($rest[2])'"
        } elseif ($rest.Count -eq 2) {
            $parsed = 0
            if (-not [int]::TryParse($rest[0], [ref]$parsed) -or $parsed -lt 0) {
                $parseError = "history: $($rest[0]): numeric argument required"
            } else {
                $count = $parsed
                $file = $rest[1]
            }
        } elseif ($rest.Count -eq 1) {
            $parsed = 0
            if ([int]::TryParse($rest[0], [ref]$parsed) -and $parsed -ge 0 -and
                -not ($Append -or $Read -or $Write)) {
                $count = $parsed
            } elseif ([int]::TryParse($rest[0], [ref]$parsed) -and $parsed -ge 0 -and
                ($Append -or $Read -or $Write) -and $rest[0] -match '^\d+$' -and
                (Test-Path -LiteralPath $rest[0])) {
                $file = $rest[0]
            } elseif ($Append -or $Read -or $Write) {
                $file = $rest[0]
            } elseif ([int]::TryParse($rest[0], [ref]$parsed) -and $parsed -ge 0) {
                $count = $parsed
            } else {
                $parseError = "history: $($rest[0]): numeric argument required"
            }
        }

        function Get-DefaultHistoryFile {
            try {
                if (Get-Command Get-PSReadLineOption -ErrorAction SilentlyContinue) {
                    $path = (Get-PSReadLineOption -ErrorAction SilentlyContinue).HistorySavePath
                    if ($path) { return $path }
                }
            } catch { }
            return Join-Path $HOME '.powershell_history'
        }

        function Get-HistoryEntries {
            # Returns @{ Number = <int>; Command = <string> }[] in order.
            # Prefers the script-scoped override set by -r/-d, else Get-History.
            if ($null -ne $script:HistoryOverride) {
                $entries = [System.Collections.Generic.List[object]]::new()
                $n = 0
                foreach ($cmd in $script:HistoryOverride) {
                    $n++
                    $entries.Add(@{ Number = $n; Command = [string]$cmd })
                }
                return $entries.ToArray()
            }
            $entries = [System.Collections.Generic.List[object]]::new()
            foreach ($item in @(Get-History -ErrorAction SilentlyContinue)) {
                if ($item -is [string]) {
                    $entries.Add(@{ Number = $entries.Count + 1; Command = $item })
                } elseif ($null -ne $item.CommandLine) {
                    $entries.Add(@{ Number = [int]$item.Id; Command = [string]$item.CommandLine })
                }
            }
            return $entries.ToArray()
        }

        function Read-HistoryFile {
            param([string]$Path)
            if (-not (Test-Path -LiteralPath $Path)) {
                Write-Error "history: ${Path}: No such file or directory"
                return $null
            }
            $lines = @(Get-Content -LiteralPath $Path -ErrorAction SilentlyContinue |
                Where-Object { $null -ne $_ -and "$_".Trim() -ne '' })
            return $lines
        }
    }

    process {
        # Pipeline input is accepted and ignored.
    }

    end {
        if ($parseError) {
            Write-Error $parseError
            return
        }

        if ($Clear) {
            $script:HistoryOverride = $null
            Clear-History -ErrorAction SilentlyContinue
            return
        }

        if ($Read) {
            $target = if ($file) { $file } else { Get-DefaultHistoryFile }
            $lines = Read-HistoryFile -Path $target
            if ($null -eq $lines) { return }
            $script:HistoryOverride = @($lines)
            if ($pattern) {
                $n = 0
                foreach ($line in $script:HistoryOverride) {
                    $n++
                    if ("$line".IndexOf($pattern, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
                        Write-Output " $n $line"
                    }
                }
            }
            return
        }

        $entries = @(Get-HistoryEntries)

        if ($PSBoundParameters.ContainsKey('Delete')) {
            if ($Delete -lt 1 -or $Delete -gt $entries.Count) {
                Write-Error "history: ${Delete}: history position out of range"
                return
            }
            $remaining = @()
            for ($k = 0; $k -lt $entries.Count; $k++) {
                if ($k -ne $Delete - 1) { $remaining += $entries[$k].Command }
            }
            $script:HistoryOverride = $remaining
            return
        }

        if ($Write -or $Append) {
            $target = if ($file) { $file } else { Get-DefaultHistoryFile }
            $parent = Split-Path -Parent $target
            if ($parent -and -not (Test-Path -LiteralPath $parent)) {
                New-Item -ItemType Directory -Path $parent -Force | Out-Null
            }
            $commands = @($entries | ForEach-Object { $_.Command })
            if ($Write) {
                Set-Content -LiteralPath $target -Value $commands -Encoding UTF8
            } else {
                Add-Content -LiteralPath $target -Value $commands -Encoding UTF8
            }
            return
        }

        $selected = $entries
        if ($pattern) {
            $selected = @($entries | Where-Object {
                $_.Command.IndexOf($pattern, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
            })
        }
        if ($null -ne $count -and $selected.Count -gt $count) {
            $selected = @($selected | Select-Object -Last $count)
        }
        foreach ($entry in $selected) {
            Write-Output " $($entry.Number) $($entry.Command)"
        }
    }
}

# Aliases take precedence over functions, so the built-in `history` alias
# (Get-History) would shadow this function. Remove it once defined.
Remove-Item -Path 'Alias:history' -Force -ErrorAction SilentlyContinue
