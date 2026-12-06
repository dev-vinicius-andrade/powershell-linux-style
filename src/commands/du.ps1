function du {
    <#
    .SYNOPSIS
        Linux-style du for PowerShell.
    .DESCRIPTION
        Wraps Get-ChildItem recursive size calculation with GNU du flag names.
        Outputs tab-separated size and path by default, matching GNU du behavior.
    .EXAMPLE
        du
    .EXAMPLE
        du -s -h /var/log
    .EXAMPLE
        du -d 1 -c /home
    .EXAMPLE
        du -a -b /tmp
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Alias('s')]
        [switch]$Summarize,

        [Alias('h')]
        [switch]$HumanReadable,

        [Alias('a')]
        [switch]$All,

        [Alias('d')]
        [int]$MaxDepth = -1,

        [Alias('c')]
        [switch]$Total,

        [Alias('b')]
        [switch]$Bytes
    )

    begin {
        function Format-DuSize {
            param([long]$Size)

            if ($HumanReadable -and -not $Bytes) {
                if ($Size -ge 1TB) {
                    return '{0:F0}T' -f ($Size / 1TB)
                } elseif ($Size -ge 1GB) {
                    return '{0:F0}G' -f ($Size / 1GB)
                } elseif ($Size -ge 1MB) {
                    return '{0:F0}M' -f ($Size / 1MB)
                } elseif ($Size -ge 1KB) {
                    return '{0:F0}K' -f ($Size / 1KB)
                } else {
                    return "$Size"
                }
            } else {
                return "$Size"
            }
        }

        function Get-DirectorySizeRecursive {
            param(
                [string]$DirPath,
                [int]$CurrentDepth,
                [int]$MaxDepthLimit,
                [System.Collections.Generic.List[string]]$OutputLines
            )

            [long]$totalSize = 0
            $items = @(Get-ChildItem -LiteralPath $DirPath -Force -ErrorAction SilentlyContinue)

            foreach ($item in $items) {
                if ($item.PSIsContainer) {
                    # Recurse into subdirectory if depth allows
                    if ($MaxDepthLimit -lt 0 -or $CurrentDepth -lt $MaxDepthLimit) {
                        $subSize = Get-DirectorySizeRecursive -DirPath $item.FullName -CurrentDepth ($CurrentDepth + 1) -MaxDepthLimit $MaxDepthLimit -OutputLines $OutputLines
                        $totalSize += $subSize

                        # Output subdirectory size unless summarizing
                        if (-not $Summarize) {
                            # Check depth constraint for output
                            if ($MaxDepthLimit -lt 0 -or ($CurrentDepth + 1) -le $MaxDepthLimit) {
                                $formattedSize = Format-DuSize -Size $subSize
                                $OutputLines.Add("$formattedSize`t$($item.FullName)")
                            }
                        }
                    }
                } else {
                    $totalSize += $item.Length

                    # Output individual file if -a is specified
                    if ($All -and -not $Summarize) {
                        # Check depth constraint for output
                        if ($MaxDepthLimit -lt 0 -or $CurrentDepth -le $MaxDepthLimit) {
                            $formattedSize = Format-DuSize -Size $item.Length
                            $OutputLines.Add("$formattedSize`t$($item.FullName)")
                        }
                    }
                }
            }

            return $totalSize
        }
    }

    process {
        # Default to current directory if no path specified
        $paths = if ($Path -and $Path.Count -gt 0) { $Path } else { @('.') }

        [long]$grandTotal = 0

        foreach ($targetPath in $paths) {
            if (-not (Test-Path -LiteralPath $targetPath)) {
                Write-Error "du: cannot access '$targetPath': No such file or directory"
                continue
            }

            $resolvedPath = (Resolve-Path -LiteralPath $targetPath).Path
            $item = Get-Item -LiteralPath $resolvedPath

            if ($item.PSIsContainer) {
                # Directory: calculate recursive size
                $outputLines = [System.Collections.Generic.List[string]]::new()
                $dirSize = Get-DirectorySizeRecursive -DirPath $resolvedPath -CurrentDepth 0 -MaxDepthLimit $MaxDepth -OutputLines $outputLines

                $grandTotal += $dirSize

                # Output collected lines first (subdirectories/files)
                foreach ($line in $outputLines) {
                    $line
                }

                # Output the directory itself
                $formattedSize = Format-DuSize -Size $dirSize
                "$formattedSize`t$resolvedPath"
            } else {
                # File: just show its size
                $fileSize = $item.Length
                $grandTotal += $fileSize

                $formattedSize = Format-DuSize -Size $fileSize
                "$formattedSize`t$resolvedPath"
            }
        }

        # Output grand total if -c specified
        if ($Total) {
            $formattedTotal = Format-DuSize -Size $grandTotal
            "$formattedTotal`ttotal"
        }
    }
}