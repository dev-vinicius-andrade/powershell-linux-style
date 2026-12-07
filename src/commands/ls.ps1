function ls {
    <#
    .SYNOPSIS
        Linux-style ls for PowerShell.
    .DESCRIPTION
        Wraps Get-ChildItem with GNU ls flag names and output formatting.
        Supports pipeline input (paths piped in) and outputs objects by default
        so downstream piping works; use -l or -1 to force text formatting.
    .EXAMPLE
        ls -la /tmp
    .EXAMPLE
        Get-Location | ls -l
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline)]
        [string[]]$Path = '.',

        [Alias('l')]
        [switch]$Long,

        [Alias('a')]
        [switch]$All,

        [switch]$AlmostAll,

        [Alias('1')]
        [switch]$OneLine,

        [switch]$Recursive,

        [Alias('h')]
        [switch]$HumanReadable,

        [Alias('t')]
        [switch]$SortByTime,

        [Alias('rev')]
 [switch]$Reverse,

        [Alias('S')]
        [switch]$SortBySize,

        [Alias('d')]
        [switch]$DirectoryOnly
    )

    process {
        foreach ($p in $Path) {
            $params = @{ Path = $p; ErrorAction = 'SilentlyContinue' }
            if ($All) { $params.Force = $true }
            if ($Recursive) { $params.Recurse = $true }
            if ($DirectoryOnly) { $params.Directory = $true }

            $items = @(Get-ChildItem @params)

            # Filter hidden unless -a or -A
            if (-not $All -and -not $AlmostAll) {
                $items = @($items | Where-Object { $_.Name -notlike '.*' })
            } elseif ($AlmostAll) {
                # -A shows hidden but not . and ..
                $items = @($items | Where-Object { $_.Name -notin '.', '..' })
            }

            # Sorting — GNU ls -t (newest first) and -S (largest first) are descending
            if ($SortByTime) {
                $items = @($items | Sort-Object LastWriteTime -Descending)
            } elseif ($SortBySize) {
                $items = @($items | Sort-Object Length -Descending)
            } else {
                $items = @($items | Sort-Object Name)
            }

            if ($Reverse) {
                [array]::Reverse($items)
            }

            # Output: objects by default, formatted text when -l or -1
            if ($Long) {
                $items | Format-LinuxOutput -Format 'ls-long'
            } elseif ($OneLine) {
                $items | Format-LinuxOutput -Format 'ls-short'
            } else {
                # Default: pass objects through for pipeline compatibility
                $items
            }
        }
    }
}