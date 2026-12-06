function sort {
    <#
    .SYNOPSIS
        Linux-style sort for PowerShell.
    .DESCRIPTION
        Wraps Sort-Object with GNU sort flag names. Accepts pipeline input
        (strings or file paths) and outputs sorted string lines by default
        for pipeline compatibility.
    .EXAMPLE
        sort file.txt
    .EXAMPLE
        Get-Content data.txt | sort -n -r
    .EXAMPLE
        sort -u -f names.txt
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('r')]
        [switch]$Reverse,

        [Alias('n')]
        [switch]$Numeric,

        [Alias('u')]
        [switch]$Unique,

        [Alias('f')]
        [switch]$IgnoreCase,

        [Alias('k')]
        [int]$Key = 0
    )

    begin {
        $script:pipelinePaths = [System.Collections.Generic.List[string]]::new()
        $script:pipelineStrings = [System.Collections.Generic.List[string]]::new()
    }

    process {
        if ($null -ne $InputObject) {
            if ($InputObject -is [System.IO.FileInfo] -or $InputObject -is [System.IO.DirectoryInfo]) {
                $script:pipelinePaths.Add($InputObject.FullName)
            } else {
                $script:pipelineStrings.Add([string]$InputObject)
            }
        }
    }

    end {
        # Merge explicit Path parameter with pipeline paths
        $allPaths = [System.Collections.Generic.List[string]]::new()
        if ($Path) { foreach ($p in $Path) { $allPaths.Add($p) } }
        foreach ($p in $script:pipelinePaths) { $allPaths.Add($p) }

        # Collect all lines from files and/or pipeline strings
        $allLines = [System.Collections.Generic.List[string]]::new()

        if ($script:pipelineStrings.Count -gt 0 -and $allPaths.Count -eq 0) {
            # Pipeline string input only
            foreach ($str in $script:pipelineStrings) {
                $lines = $str -split "`n"
                foreach ($line in $lines) {
                    $line = $line.TrimEnd("`r")
                    $allLines.Add($line)
                }
            }
        } elseif ($allPaths.Count -gt 0) {
            # File paths (may also have pipeline strings mixed in)
            foreach ($str in $script:pipelineStrings) {
                $lines = $str -split "`n"
                foreach ($line in $lines) {
                    $line = $line.TrimEnd("`r")
                    $allLines.Add($line)
                }
            }
            foreach ($filePath in $allPaths) {
                if (-not (Test-Path -LiteralPath $filePath)) {
                    continue
                }
                $content = Get-Content -LiteralPath $filePath -ErrorAction SilentlyContinue
                if ($null -eq $content) { continue }
                foreach ($line in $content) {
                    $allLines.Add($line)
                }
            }
        }

        # Empty input returns nothing
        if ($allLines.Count -eq 0) { return }

        # Build sort expression
        if ($Key -gt 0) {
            # Sort by field N (1-based, space-delimited)
            $fieldIndex = $Key - 1
            if ($Numeric) {
                $sortExpr = {
                    $fields = $_ -split '\s+'
                    if ($fieldIndex -lt $fields.Count) {
                        $val = $fields[$fieldIndex]
                        try { [double]$val } catch { 0 }
                    } else { 0 }
                }
            } elseif ($IgnoreCase) {
                $sortExpr = {
                    $fields = $_ -split '\s+'
                    if ($fieldIndex -lt $fields.Count) {
                        $fields[$fieldIndex].ToLower()
                    } else { '' }
                }
            } else {
                $sortExpr = {
                    $fields = $_ -split '\s+'
                    if ($fieldIndex -lt $fields.Count) {
                        $fields[$fieldIndex]
                    } else { '' }
                }
            }
        } elseif ($Numeric) {
            $sortExpr = {
                try { [double]$_ } catch { 0 }
            }
        } elseif ($IgnoreCase) {
            $sortExpr = { $_.ToLower() }
        } else {
            $sortExpr = { $_ }
        }

        # Perform sort
        $sorted = $allLines | Sort-Object -Property $sortExpr -Descending:$Reverse

        # Apply unique filter if requested
        if ($Unique) {
            if ($IgnoreCase) {
                $seen = [System.Collections.Generic.HashSet[string]]::new(
                    [System.StringComparer]::OrdinalIgnoreCase
                )
                $result = [System.Collections.Generic.List[string]]::new()
                foreach ($item in $sorted) {
                    if ($seen.Add($item)) {
                        $result.Add($item)
                    }
                }
                $sorted = $result
            } else {
                $seen = [System.Collections.Generic.HashSet[string]]::new()
                $result = [System.Collections.Generic.List[string]]::new()
                foreach ($item in $sorted) {
                    if ($seen.Add($item)) {
                        $result.Add($item)
                    }
                }
                $sorted = $result
            }
        }

        # Output sorted lines as strings
        foreach ($line in $sorted) {
            Write-Output $line
        }
    }
}