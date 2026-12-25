function less {
    <#
    .SYNOPSIS
        Linux-style less for PowerShell.
    .DESCRIPTION
        Delegates to the native less executable when available; otherwise falls back
        to Out-Host -Paging. Accepts file paths as arguments or text content from
        the pipeline (like `cat file | less`).
    .NOTES
        Deviations from GNU less:
        - -n in GNU less SUPPRESSES line numbers. Because PowerShell aliases are
          case-insensitive, -N and -n cannot be distinguished here, so BOTH turn
          line numbers ON.
        - GNU -s (squeeze blank lines) has no mapping; -S (chop long lines) is
          spelled out as -ChopLongLines, because -s would collide with -S
          case-insensitively.
        - GNU -f (force open) has no mapping; -F (quit if one screen) is spelled
          out as -QuitIfOneScreen, because -f would collide with -F
          case-insensitively.
        - The native pager writes to the host; the built-in fallback pages
          via Out-Host and also returns the (optionally numbered) lines on
          the pipeline, so scripted capture works without a native less.
    .EXAMPLE
        less ./longfile.log
    .EXAMPLE
        Get-Content log.txt | less -N
    .EXAMPLE
        cat log.txt | less -i
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        # Deviation: -n in GNU less suppresses numbers; here both -N and -n
        # (same alias, case-insensitive) turn numbers ON.
        [Alias('N')]
        [switch]$LineNumbers,

        [Alias('i')]
        [switch]$IgnoreCase,

        # Native -S. No single-letter alias: -s would collide case-insensitively.
        [switch]$ChopLongLines,

        # Native -F. No single-letter alias: -f would collide case-insensitively.
        [switch]$QuitIfOneScreen
    )

    begin {
        $lines = @()
        if ($Path) {
            foreach ($p in $Path) {
                $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($p)
                if (-not (Test-Path -LiteralPath $resolved)) {
                    $ex = [System.IO.FileNotFoundException]::new("less: ${p}: No such file or directory")
                    $err = [System.Management.Automation.ErrorRecord]::new($ex, 'LessPathNotFound', 'ObjectNotFound', $p)
                    $PSCmdlet.ThrowTerminatingError($err)
                }
            }
        }
    }

    process {
        if ($null -ne $InputObject) {
            if ($InputObject -is [System.IO.FileInfo] -or $InputObject -is [System.IO.DirectoryInfo]) {
                if (-not $Path) { $Path = @() }
                $Path += $InputObject.FullName
            } else {
                $lines += $InputObject.ToString()
            }
        }
    }

    end {
        # Resolve the native less executable
        $lessCmd = Get-Command less -CommandType Application -ErrorAction SilentlyContinue
        $lessExe = if ($lessCmd) { $lessCmd.Source } else { $null }

        $lessArgs = @()
        if ($LineNumbers)      { $lessArgs += '-N' }
        if ($IgnoreCase)       { $lessArgs += '-i' }
        if ($ChopLongLines)    { $lessArgs += '-S' }
        if ($QuitIfOneScreen)  { $lessArgs += '-F' }

        if ($lessExe) {
            # Non-interactive (no TTY): native less prints plainly, and its
            # output flows on the pipeline so chains and tests can capture it.
            # Interactive use keeps the full-screen pager via the host.
            $LASTEXITCODE = 0
            if ($Path) {
                & $lessExe @lessArgs @Path
            } else {
                $lines | & $lessExe @lessArgs
            }
            # A .ps1 pager (e.g. a test double) does not set $LASTEXITCODE;
            # only treat a non-zero value as failure.
            if ($null -ne $LASTEXITCODE -and $LASTEXITCODE -ne 0) {
                $ex = [System.Management.Automation.ApplicationFailedException]::new("less: exited with status $LASTEXITCODE")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'LessNonZeroExit', 'OperationStopped', $null)
                $PSCmdlet.ThrowTerminatingError($err)
            }
        } else {
            Invoke-BuiltinPager -Lines $lines -Paths $Path -LineNumbers:$LineNumbers
        }
    }
}

function Invoke-BuiltinPager {
    # Fallback pager when the native less binary is unavailable.
    param(
        [string[]]$Lines,
        [string[]]$Paths,
        [switch]$LineNumbers
    )

    $content = @()
    if ($Paths) {
        foreach ($p in $Paths) {
            $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($p)
            $content += Get-Content -LiteralPath $resolved
        }
    } else {
        $content = $Lines
    }

    if ($LineNumbers) {
        for ($i = 0; $i -lt $content.Count; $i++) {
            $formatted = '{0,6} {1}' -f ($i + 1), $content[$i]
            Out-Host -InputObject $formatted -Paging
            $formatted
        }
    } else {
        foreach ($line in $content) {
            Out-Host -InputObject $line -Paging
            $line
        }
    }
}
