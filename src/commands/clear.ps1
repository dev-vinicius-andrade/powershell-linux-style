function clear {
    <#
    .SYNOPSIS
        Linux-style clear for PowerShell.
    .DESCRIPTION
        Clears the terminal screen. Uses [Console]::Clear() when available
        and falls back to an ANSI escape sequence in non-interactive hosts.
        Produces no output. Pipeline input is accepted and ignored.
        -x clears scrollback too where supported; PowerShell has no scrollback
        API, so a warning is issued and only the visible screen is cleared.
        -T accepts a terminal type for GNU compatibility; it is ignored.
    .EXAMPLE
        clear
    .EXAMPLE
        clear -x
    .EXAMPLE
        clear -T xterm
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('x')]
        [switch]$ClearScrollback,

        [Alias('T')]
        [string]$Terminal
    )

    begin {
        $cleared = $false
    }

    process {
        if ($cleared) {
            return
        }
        $cleared = $true

        if ($ClearScrollback) {
            Write-Warning 'clear: -x (clear scrollback) is not supported by this host; only the visible screen is cleared.'
        }

        if ($PSBoundParameters.ContainsKey('Terminal')) {
            Write-Warning "clear: -T '$Terminal' is ignored; terminal type is not configurable."
        }

        try {
            [Console]::Clear()
        }
        catch {
            try {
                [Console]::Out.Write([char]27 + "[2J" + [char]27 + "[H")
            }
            catch {
                # Non-interactive host with no usable console: nothing to clear.
            }
        }
    }
}
