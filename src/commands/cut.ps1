function cut {
    <#
    .SYNOPSIS
        Linux-style cut for PowerShell.
    .DESCRIPTION
        Extracts fields, characters, or bytes from text lines with GNU cut flag names.
        Accepts pipeline input (strings or file paths) and outputs selected portions
        as strings for pipeline compatibility.
    .EXAMPLE
        cut -f 1,3 data.tsv
    .EXAMPLE
        Get-Content log.txt | cut -d ',' -f 2
    .EXAMPLE
        echo "hello world" | cut -c 1-5
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('d')]
        [string]$Delimiter = "`t",

        [Alias('f')]
        [string[]]$Fields,

        [Alias('c')]
        [string[]]$Characters,

        [Alias('b')]
        [string[]]$Bytes,

        [Alias('s')]
        [switch]$OnlyDelimited,

        [Parameter(ValueFromRemainingArguments)]
        [string[]]$RemainingArgs
    )

    begin {
        $pipelinePaths = [System.Collections.Generic.List[string]]::new()
        $pipelineStrings = [System.Collections.Generic.List[string]]::new()

        # Parse range list into sorted set; negative values = open-ended sentinels
        $fieldIndices = $null
        $charIndices = $null
        $byteIndices = $null

        if ($Fields) {
            $set = [System.Collections.Generic.SortedSet[int]]::new()
            foreach ($seg in $Fields) { foreach ($part in ($seg -split ',')) {
                $part = $part.Trim()
                if ([string]::IsNullOrEmpty($part)) { continue }
                if ($part -match '^(\d+)-(\d+)$') {
                    for ($i = [int]$Matches[1]; $i -le [int]$Matches[2]; $i++) { [void]$set.Add($i) }
                } elseif ($part -match '^(\d+)-$') {
                    [void]$set.Add(-[int]$Matches[1])
                } elseif ($part -match '^\d+$') {
                    [void]$set.Add([int]$part)
                }
            }
            }
            $fieldIndices = $set
        }

        if ($Characters) {
            $set = [System.Collections.Generic.SortedSet[int]]::new()
            foreach ($seg in $Characters) { foreach ($part in ($seg -split ',')) {
                $part = $part.Trim()
                if ([string]::IsNullOrEmpty($part)) { continue }
                if ($part -match '^(\d+)-(\d+)$') {
                    for ($i = [int]$Matches[1]; $i -le [int]$Matches[2]; $i++) { [void]$set.Add($i) }
                } elseif ($part -match '^(\d+)-$') {
                    [void]$set.Add(-[int]$Matches[1])
                } elseif ($part -match '^\d+$') {
                    [void]$set.Add([int]$part)
                }
            }
            }
            $charIndices = $set
        }

        if ($Bytes) {
            $set = [System.Collections.Generic.SortedSet[int]]::new()
            foreach ($seg in $Bytes) { foreach ($part in ($seg -split ',')) {
                $part = $part.Trim()
                if ([string]::IsNullOrEmpty($part)) { continue }
                if ($part -match '^(\d+)-(\d+)$') {
                    for ($i = [int]$Matches[1]; $i -le [int]$Matches[2]; $i++) { [void]$set.Add($i) }
                } elseif ($part -match '^(\d+)-$') {
                    [void]$set.Add(-[int]$Matches[1])
                } elseif ($part -match '^\d+$') {
                    [void]$set.Add([int]$part)
                }
            }
            }
            $byteIndices = $set
        }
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
        # Merge explicit Path parameter with RemainingArgs and pipeline paths
        $allPaths = [System.Collections.Generic.List[string]]::new()
        if ($Path) { foreach ($p in $Path) { $allPaths.Add($p) } }
        if ($RemainingArgs) { foreach ($p in $RemainingArgs) { $allPaths.Add($p) } }
        foreach ($p in $pipelinePaths) { $allPaths.Add($p) }

        # Collect all lines
        $allLines = [System.Collections.Generic.List[string]]::new()

        if ($pipelineStrings.Count -gt 0 -and $allPaths.Count -eq 0) {
            foreach ($str in $pipelineStrings) {
                $lines = $str -split "`n"
                foreach ($line in $lines) {
                    $line = $line.TrimEnd("`r")
                    $allLines.Add($line)
                }
            }
        } elseif ($allPaths.Count -gt 0) {
            foreach ($str in $pipelineStrings) {
                $lines = $str -split "`n"
                foreach ($line in $lines) {
                    $line = $line.TrimEnd("`r")
                    $allLines.Add($line)
                }
            }
            foreach ($filePath in $allPaths) {
                if (-not (Test-Path -LiteralPath $filePath)) { continue }
                $content = Get-Content -LiteralPath $filePath -ErrorAction SilentlyContinue
                if ($null -eq $content) { continue }
                foreach ($line in $content) {
                    $allLines.Add($line)
                }
            }
        }

        # Empty input returns nothing
        if ($allLines.Count -eq 0) { return }

        foreach ($line in $allLines) {
            # Field mode
            if ($null -ne $fieldIndices) {
                # Skip lines without delimiter when -s is set
                if ($OnlyDelimited -and -not $line.Contains($Delimiter)) {
                    continue
                }

                $parts = $line.Split([string[]]@($Delimiter), [System.StringSplitOptions]::None)
                # Expand indices including open-ended ranges
                $expanded = [System.Collections.Generic.SortedSet[int]]::new()
                foreach ($idx in $fieldIndices) {
                    if ($idx -lt 0) {
                        $start = -$idx
                        for ($i = $start; $i -le $parts.Count; $i++) { [void]$expanded.Add($i) }
                    } else {
                        [void]$expanded.Add($idx)
                    }
                }
                $selected = [System.Collections.Generic.List[string]]::new()
                foreach ($idx in $expanded) {
                    if ($idx -ge 1 -and $idx -le $parts.Count) {
                        $selected.Add($parts[$idx - 1])
                    }
                }
                Write-Output ($selected -join $Delimiter)
                continue
            }

            # Character mode
            if ($null -ne $charIndices) {
                $expanded = [System.Collections.Generic.SortedSet[int]]::new()
                foreach ($idx in $charIndices) {
                    if ($idx -lt 0) {
                        $start = -$idx
                        for ($i = $start; $i -le $line.Length; $i++) { [void]$expanded.Add($i) }
                    } else {
                        [void]$expanded.Add($idx)
                    }
                }
                $chars = [System.Collections.Generic.List[char]]::new()
                foreach ($idx in $expanded) {
                    if ($idx -ge 1 -and $idx -le $line.Length) {
                        $chars.Add($line[$idx - 1])
                    }
                }
                Write-Output (-join $chars)
                continue
            }

            # Byte mode (approximate as characters)
            if ($null -ne $byteIndices) {
                $expanded = [System.Collections.Generic.SortedSet[int]]::new()
                foreach ($idx in $byteIndices) {
                    if ($idx -lt 0) {
                        $start = -$idx
                        for ($i = $start; $i -le $line.Length; $i++) { [void]$expanded.Add($i) }
                    } else {
                        [void]$expanded.Add($idx)
                    }
                }
                $chars = [System.Collections.Generic.List[char]]::new()
                foreach ($idx in $expanded) {
                    if ($idx -ge 1 -and $idx -le $line.Length) {
                        $chars.Add($line[$idx - 1])
                    }
                }
                Write-Output (-join $chars)
                continue
            }
        }
    }
}