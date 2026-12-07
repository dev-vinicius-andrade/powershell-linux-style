function grep {
    <#
    .SYNOPSIS
        Linux-style grep for PowerShell.
    .DESCRIPTION
        Wraps Select-String with GNU grep flag names. Accepts pipeline input
        (strings or file paths) and outputs rich match objects by default for
        downstream piping; use -n or --color to get formatted text output.
    .EXAMPLE
        grep -rn "TODO" ./src
    .EXAMPLE
        Get-Content log.txt | grep -i "error"
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Pattern,

        [Parameter(Position = 1)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('i')]
        [switch]$IgnoreCase,

        [Alias('r')]
        [switch]$Recursive,

        [Alias('n')]
        [switch]$LineNumber,

        [Alias('l')]
        [switch]$FilesOnly,

        [Alias('c')]
        [switch]$Count,

        [Alias('v')]
        [switch]$InvertMatch,

        [Alias('w')]
        [switch]$WordRegexp,

        [Alias('x')]
        [switch]$LineRegexp,

        [Alias('o')]
        [switch]$OnlyMatching,

        [Alias('q')]
        [switch]$Quiet,

        [Alias('E')]
        [switch]$ExtendedRegexp,

        [Alias('F')]
        [switch]$FixedStrings,

        [switch]$WithFilename,

        [switch]$NoFilename,

        [Alias('m')]
        [int]$MaxCount = 0,

        [ValidateSet('never', 'always', 'auto')]
        [string]$Color = 'auto'
    )

    begin {
        # Select-String is case-insensitive by default; GNU grep is case-sensitive.
        # Only set CaseSensitive=$false when -i is explicitly passed.
        $selectParams = @{ Pattern = $Pattern; ErrorAction = 'SilentlyContinue' }
        if (-not $IgnoreCase) { $selectParams.CaseSensitive = $true }
        if ($FixedStrings) { $selectParams.SimpleMatch = $true }

        # Build regex modifiers
        if ($WordRegexp) { $Pattern = "\b$Pattern\b"; $selectParams.Pattern = $Pattern }
        if ($LineRegexp) { $Pattern = "^$Pattern$"; $selectParams.Pattern = $Pattern }

        # Collect pipeline strings separately from file paths
        $pipelineStrings = [System.Collections.Generic.List[string]]::new()
        $pipelinePaths = [System.Collections.Generic.List[string]]::new()
    }

    process {
        if ($null -ne $InputObject) {
            if ($InputObject -is [System.IO.FileInfo] -or $InputObject -is [System.IO.DirectoryInfo]) {
                $pipelinePaths.Add($InputObject.FullName)
            } else {
                $pipelineStrings.Add([string]$InputObject)
            }
        }
    }

    end {
        # Merge explicit Path parameter with pipeline paths
        $allPaths = [System.Collections.Generic.List[string]]::new()
        if ($Path) { foreach ($p in $Path) { $allPaths.Add($p) } }
        foreach ($p in $pipelinePaths) { $allPaths.Add($p) }

        # Handle pipeline string input (no file paths)
        if ($pipelineStrings.Count -gt 0 -and $allPaths.Count -eq 0) {
            $emitted = 0
            foreach ($line in $pipelineStrings) {
                if ($MaxCount -gt 0 -and $emitted -ge $MaxCount) { break }
                $matchResults = @($line | Select-String @selectParams)
                if ($InvertMatch) {
                    if ($matchResults.Count -eq 0) { Write-Output $line; $emitted++ }
                } else {
                    if ($MaxCount -gt 0) {
                        $remaining = $MaxCount - $emitted
                        if ($matchResults.Count -gt $remaining) {
                            $matchResults = @($matchResults | Select-Object -First $remaining)
                        }
                    }
                    $matchResults
                    $emitted += $matchResults.Count
                }
            }
            return
        }

        # Expand recursive paths
        if ($Recursive -and $allPaths.Count -gt 0) {
            $files = Get-ChildItem -Path $allPaths -Recurse -File -ErrorAction SilentlyContinue
            $searchPaths = @($files.FullName)
        } elseif ($allPaths.Count -gt 0) {
            $searchPaths = @($allPaths)
        } else {
            $searchPaths = @('.')
        }

        foreach ($sp in $searchPaths) {
            $results = @(Select-String -Path $sp @selectParams)

            if ($InvertMatch) {
                $allLines = @(Get-Content -Path $sp -ErrorAction SilentlyContinue)
                $matchedLineNums = @($results | Select-Object -ExpandProperty LineNumber)
                $lineIdx = 0
                $results = @($allLines | Where-Object { $lineIdx++; $lineIdx -notin $matchedLineNums })
            }

            if ($MaxCount -gt 0) {
                $results = @($results | Select-Object -First $MaxCount)
            }

            if ($Quiet) {
                if ($results.Count -gt 0) { return $true }
                continue
            }

            if ($Count) {
                $countVal = $results.Count
                if ($WithFilename -or ($searchPaths.Count -gt 1 -and -not $NoFilename)) {
                    '{0}:{1}' -f $sp, $countVal
                } else {
                    $countVal
                }
                continue
            }

            if ($FilesOnly) {
                if ($results.Count -gt 0) { $sp }
                continue
            }

            if ($OnlyMatching) {
                $results | ForEach-Object { $_.Matches.Value }
                continue
            }

            # Default: output match objects for pipeline compatibility
            if ($LineNumber -or $Color -eq 'always') {
                $results | Format-LinuxOutput -Format 'grep'
            } else {
                $results
            }
        }
    }
}