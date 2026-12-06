function find {
    <#
    .SYNOPSIS
        Linux-style find for PowerShell.
    .DESCRIPTION
        Wraps Get-ChildItem -Recurse with GNU find flag names.
        Outputs full paths as strings by default, matching GNU find behavior.
    .EXAMPLE
        find /tmp -name "*.txt"
    .EXAMPLE
        find . -type f -maxdepth 2
    .EXAMPLE
        find -iname "README*" -size +1k
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Path = '.',

        [string]$Name,

        [ValidateSet('f', 'd')]
        [string]$Type,

        [string]$Size,

        [int]$ModifiedTime,

        [int]$MaxDepth = -1,

        [string]$IName
    )

    begin {
        function ConvertTo-Bytes {
            param([string]$Spec)

            $spec = $Spec.Trim()
            $prefix = ''
            if ($spec.StartsWith('+') -or $spec.StartsWith('-')) {
                $prefix = $spec[0]
                $spec = $spec.Substring(1)
            }

            $multiplier = 1
            if ($spec -match '^(\d+(?:\.\d+)?)([bkMG])?$') {
                $value = [double]$Matches[1]
                $suffix = $Matches[2]
                switch ($suffix) {
                    'b' { $multiplier = 1 }
                    'k' { $multiplier = 1024 }
                    'M' { $multiplier = 1024 * 1024 }
                    'G' { $multiplier = 1024 * 1024 * 1024 }
                    default { $multiplier = 1 }
                }
                return @{ Prefix = $prefix; Bytes = [long]($value * $multiplier) }
            }
            return $null
        }
    }

    process {
        # Resolve the search path to absolute form for comparison
        $resolvedPath = $null
        try {
            $resolvedPath = (Resolve-Path -Path $Path -ErrorAction Stop).Path
        } catch {
            # Path doesn't exist - return nothing silently
            return
        }

        # Build Get-ChildItem parameters
        $gciParams = @{
            Path = $Path
            ErrorAction = 'SilentlyContinue'
            Force = $true
        }

        # Handle maxdepth: use -Depth parameter (PowerShell 5+) or manual filtering
        if ($MaxDepth -ge 0) {
            # Get-ChildItem -Depth is available in PS 5+
            $gciParams.Depth = $MaxDepth
            $gciParams.Recurse = $true
        } else {
            $gciParams.Recurse = $true
        }

        # Filter by type at GCI level when possible
        if ($Type -eq 'f') {
            $gciParams.File = $true
        } elseif ($Type -eq 'd') {
            $gciParams.Directory = $true
        }

        # Parse size spec if provided
        $sizeInfo = $null
        if ($Size) {
            $sizeInfo = ConvertTo-Bytes -Spec $Size
        }

        # Calculate mtime cutoff if provided
        $mtimeCutoff = $null
        if ($PSBoundParameters.ContainsKey('ModifiedTime')) {
            if ($ModifiedTime -lt 0) {
                # Negative means within last N days
                $mtimeCutoff = (Get-Date).AddDays($ModifiedTime)
            } else {
                # Positive means older than N days ago
                $mtimeCutoff = (Get-Date).AddDays(-$ModifiedTime)
            }
        }

        # Execute search
        $items = @(Get-ChildItem @gciParams)

        # If no items found (empty directory), return nothing
        if ($items.Count -eq 0) {
            return
        }

        # Apply filters
        foreach ($item in $items) {
            # Exclude the root search path itself (GNU find lists contents, not the start point)
            if ($item.FullName -eq $resolvedPath) {
                continue
            }

            $match = $true

            # Name filter (case-sensitive wildcard match)
            if ($Name) {
                if ($item.Name -notlike $Name) {
                    $match = $false
                }
            }

            # Case-insensitive name filter
            if ($IName) {
                if ($item.Name -inotlike $IName) {
                    $match = $false
                }
            }

            # Type filter (already handled by GCI params, but double-check)
            if ($Type -eq 'f' -and $item.PSIsContainer) {
                $match = $false
            } elseif ($Type -eq 'd' -and -not $item.PSIsContainer) {
                $match = $false
            }

            # Size filter
            if ($sizeInfo -and $match) {
                $fileSize = if ($item.PSIsContainer) { 0 } else { $item.Length }
                $targetBytes = $sizeInfo.Bytes
                switch ($sizeInfo.Prefix) {
                    '+' { if ($fileSize -le $targetBytes) { $match = $false } }
                    '-' { if ($fileSize -ge $targetBytes) { $match = $false } }
                    default { if ($fileSize -ne $targetBytes) { $match = $false } }
                }
            }

            # Mtime filter
            if ($mtimeCutoff -and $match) {
                if ($ModifiedTime -lt 0) {
                    # Within last N days: item must be newer than cutoff
                    if ($item.LastWriteTime -lt $mtimeCutoff) {
                        $match = $false
                    }
                } else {
                    # Older than N days: item must be older than cutoff
                    if ($item.LastWriteTime -gt $mtimeCutoff) {
                        $match = $false
                    }
                }
            }

            if ($match) {
                # Output full path as string (GNU find behavior)
                $item.FullName
            }
        }
    }
}