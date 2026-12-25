function more {
    <#
    .SYNOPSIS
        Linux-style more pager for PowerShell.
    .DESCRIPTION
        Pages content one screen at a time, Linux/Bash style.

        When the native more executable exists, it is delegated to: file paths
        are passed as arguments and pipeline content is sent via stdin. Note
        that PowerShell already ships a built-in 'more' (a function wrapping
        Out-Host -Paging on Unix, more.com on Windows); while this module is
        loaded, its more shadows the built-in.

        Non-TTY behavior: when stdout is not a terminal, native more simply
        prints the full content, which is what makes scripted use possible.

        Unmapped GNU flags: -p (no scroll/clear) and -u (underlining) are not
        mapped; -d is covered by native behavior and not exposed.
    .EXAMPLE
        more ./longfile.log
    .EXAMPLE
        Get-Content app.log | more
    .EXAMPLE
        more -s build-output.txt
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('c')]
        [switch]$ClearScreen,

        [Alias('s')]
        [switch]$Squeeze
    )

    begin {
        $pipelineLines = [System.Collections.Generic.List[string]]::new()
        $pipelinePaths = [System.Collections.Generic.List[string]]::new()
    }

    process {
        if ($null -ne $InputObject) {
            if ($InputObject -is [System.IO.FileInfo] -or $InputObject -is [System.IO.DirectoryInfo]) {
                $pipelinePaths.Add($InputObject.FullName)
            } else {
                $pipelineLines.Add([string]$InputObject)
            }
        }
    }

    end {
        # Get-Command can return several (e.g. /usr/bin/more and /bin/more);
        # take only the first, or .Source becomes a joined string.
        $pagerCmd = Get-Command more -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1

        # Merge explicit Path parameter with pipeline paths
        $allPaths = @()
        if ($Path) { $allPaths += $Path }
        $allPaths += $pipelinePaths

        # Build native flags
        $moreArgs = @()
        if ($ClearScreen) { $moreArgs += '-c' }
        if ($Squeeze)     { $moreArgs += '-s' }

        if ($pagerCmd) {
            # A host-injected LD_LIBRARY_PATH (e.g. a Nix glibc) can break
            # system binaries like /usr/bin/more with a symbol lookup error.
            # Clear it for the native call, then restore it.
            $savedLdLibraryPath = $env:LD_LIBRARY_PATH
            try {
                $env:LD_LIBRARY_PATH = $null
                if ($allPaths.Count -gt 0) {
                    # File paths go straight to the native pager as arguments
                    & $pagerCmd.Source @moreArgs @allPaths
                } elseif ($pipelineLines.Count -gt 0) {
                    # Pipeline content via stdin (pagers write to the host, return nothing)
                    $pipelineLines | & $pagerCmd.Source @moreArgs
                } else {
                    # No input at all: let the native pager run with just its flags
                    & $pagerCmd.Source @moreArgs
                }
            } finally {
                $env:LD_LIBRARY_PATH = $savedLdLibraryPath
            }
            return
        }

        # No native binary: built-in pager over collected lines
        $linesToPage = @()
        if ($allPaths.Count -gt 0) {
            foreach ($p in $allPaths) {
                $linesToPage += @(Get-Content -LiteralPath $p -ErrorAction Stop)
            }
        } else {
            $linesToPage = $pipelineLines
        }
        Invoke-BuiltinPager -Lines $linesToPage
    }
}

function Invoke-BuiltinPager {
    <#
    .SYNOPSIS
        Internal fallback pager used when no native more binary exists.
    #>
    param(
        [AllowEmptyCollection()]
        [string[]]$Lines
    )

    # Out-Host -Paging pages interactively when a terminal is attached;
    # it degrades to plain output otherwise. Nothing reaches the pipeline.
    if ($Lines.Count -gt 0) {
        $Lines | Out-Host -Paging
    }
}
