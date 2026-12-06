function uniq {
    <#
    .SYNOPSIS
        Linux-style uniq for PowerShell.
    .DESCRIPTION
        Removes adjacent duplicate lines from input, matching GNU uniq behavior.
        Accepts pipeline input (strings or file paths) and outputs string lines
        for downstream piping. Only adjacent duplicates are removed; non-adjacent
        duplicates are preserved.
    .EXAMPLE
        uniq file.txt
    .EXAMPLE
        Get-Content log.txt | uniq -c
    .EXAMPLE
        "a","a","b","a" | uniq
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('c')]
        [switch]$Count,

        [Alias('d')]
        [switch]$Repeated,

        [Alias('u')]
        [switch]$UniqueOnly,

        [Alias('i')]
        [switch]$IgnoreCase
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

        # Collect all lines from either pipeline strings or file paths
        $allLines = [System.Collections.Generic.List[string]]::new()

        if ($script:pipelineStrings.Count -gt 0 -and $allPaths.Count -eq 0) {
            foreach ($str in $script:pipelineStrings) {
                $lines = $str -split "`n"
                foreach ($line in $lines) {
                    $allLines.Add($line.TrimEnd("`r"))
                }
            }
        } elseif ($allPaths.Count -gt 0) {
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

        # If no lines collected, return nothing
        if ($allLines.Count -eq 0) { return }

        # Group adjacent duplicates using GNU uniq logic
        $groups = [System.Collections.Generic.List[hashtable]]::new()
        $currentLine = $allLines[0]
        $currentCount = 1

        for ($idx = 1; $idx -lt $allLines.Count; $idx++) {
            $nextLine = $allLines[$idx]

            # Compare: case-insensitive if -i flag is set
            $areEqual = if ($IgnoreCase) {
                $currentLine.Equals($nextLine, [System.StringComparison]::OrdinalIgnoreCase)
            } else {
                $currentLine -ceq $nextLine
            }

            if ($areEqual) {
                $currentCount++
            } else {
                $groups.Add(@{ Line = $currentLine; Count = $currentCount })
                $currentLine = $nextLine
                $currentCount = 1
            }
        }
        # Add the last group
        $groups.Add(@{ Line = $currentLine; Count = $currentCount })

        # Output based on flags
        foreach ($group in $groups) {
            if ($Count) {
                # -c: prefix with count
                '{0,7} {1}' -f $group.Count, $group.Line
            } elseif ($Repeated) {
                # -d: only print lines that had duplicates (count > 1)
                if ($group.Count -gt 1) {
                    $group.Line
                }
            } elseif ($UniqueOnly) {
                # -u: only print lines that were unique (count == 1)
                if ($group.Count -eq 1) {
                    $group.Line
                }
            } else {
                # Default: print one copy of each adjacent group
                $group.Line
            }
        }
    }
}