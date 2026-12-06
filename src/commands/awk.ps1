function awk {
    <#
    .SYNOPSIS
        Simplified Linux-style awk for PowerShell.
    .DESCRIPTION
        A limited implementation of awk for pattern scanning and field extraction.
        Supports basic field references ($0, $1, $2, ..., $NF), print statements,
        simple pattern matching (/pattern/), and built-in variables NR and NF.

        LIMITATIONS: This is NOT a full awk implementation. Unsupported features include:
        - BEGIN/END blocks
        - Complex expressions or arithmetic
        - printf formatting
        - User-defined functions
        - Associative arrays
        - Multi-line records (RS changes)
        - Conditional statements (if/else in actions)
        - The -v flag is accepted but variables are not usable in expressions

        For full awk functionality, use gawk or mawk directly.
    .EXAMPLE
        echo "one two three" | awk '{ print $2 }'
    .EXAMPLE
        awk -F , '{ print $1, $3 }' data.csv
    .EXAMPLE
        Get-Content log.txt | awk '/error/ { print NR, $0 }'
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Program,

        [Parameter(Position = 1, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('F')]
        [string]$FieldSeparator = ' ',

        [Alias('v')]
        [string[]]$Variables
    )

    begin {
        $script:pipelinePaths = [System.Collections.Generic.List[string]]::new()
        $script:pipelineStrings = [System.Collections.Generic.List[string]]::new()
        $script:recordNumber = 0

        # Warn about -v variables (not supported in this simplified implementation)
        if ($Variables -and $Variables.Count -gt 0) {
            Write-Warning "awk: -v variable assignments are accepted but not usable in this simplified implementation."
        }

        # Parse the awk program
        $script:parsedProgram = Parse-AwkProgram -Program $Program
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
                    Write-Error "awk: cannot open '$filePath': No such file or directory"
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

        # Process each line
        foreach ($line in $allLines) {
            $script:recordNumber++

            # Split the line into fields
            if ($FieldSeparator -eq ' ') {
                # Default whitespace splitting (like real awk)
                $fields = @($line -split '\s+' | Where-Object { $_ -ne '' })
            } else {
                $fields = @($line -split [regex]::Escape($FieldSeparator))
            }

            $nf = $fields.Count

            # Check pattern match if present
            if ($script:parsedProgram.Pattern) {
                if ($line -notmatch $script:parsedProgram.Pattern) {
                    continue
                }
            }

            # Execute the action
            if ($script:parsedProgram.Action -eq 'print') {
                $output = Execute-AwkPrint -Fields $fields -FieldRefs $script:parsedProgram.FieldRefs -Line $line -NR $script:recordNumber -NF $nf -OutputSeparator $script:parsedProgram.OutputSeparator
                if ($null -ne $output) {
                    Write-Output $output
                }
            }
        }
    }
}

function Parse-AwkProgram {
    param([string]$Program)

    $result = @{
        Pattern = $null
        Action = $null
        FieldRefs = @()
        OutputSeparator = ' '
    }

    # Remove outer braces if present
    $trimmed = $Program.Trim()

    # Check for pattern/action format: /pattern/ { action }
    if ($trimmed -match '^/(.+?)/\s*\{(.+)\}\s*$') {
        $result.Pattern = $Matches[1]
        $actionBlock = $Matches[2].Trim()
    } elseif ($trimmed -match '^\{(.+)\}\s*$') {
        # Action only: { action }
        $actionBlock = $Matches[1].Trim()
    } else {
        # Try to handle bare pattern without braces (just filter)
        if ($trimmed -match '^/(.+?)$') {
            $result.Pattern = $Matches[1]
            $result.Action = 'print'
            $result.FieldRefs = @(0)  # print $0
            return $result
        }
        # Fallback: treat as action block
        $actionBlock = $trimmed.TrimStart('{').TrimEnd('}').Trim()
    }

    # Parse print statement
    if ($actionBlock -match '^\s*print\s+(.+)$') {
        $result.Action = 'print'
        $printArgs = $Matches[1].Trim()

        # Check for comma-separated fields (output separator is space by default)
        # Handle: print $1, $3 or print $1 $2
        $fieldRefs = @()

        # Split by comma first
        if ($printArgs -match ',') {
            $parts = $printArgs -split ','
            foreach ($part in $parts) {
                $part = $part.Trim()
                if ($part -match '^\$(\d+)$') {
                    $fieldRefs += [int]$Matches[1]
                } elseif ($part -eq '$NF' -or $part -eq 'NF') {
                    $fieldRefs += -1  # Special marker for NF
                } elseif ($part -eq '$NR' -or $part -eq 'NR') {
                    $fieldRefs += -2  # Special marker for NR
                } elseif ($part -eq '$0') {
                    $fieldRefs += 0
                }
            }
        } else {
            # Space-separated or single field
            $tokens = $printArgs -split '\s+'
            foreach ($token in $tokens) {
                $token = $token.Trim()
                if ($token -match '^\$(\d+)$') {
                    $fieldRefs += [int]$Matches[1]
                } elseif ($token -eq '$NF' -or $token -eq 'NF') {
                    $fieldRefs += -1
                } elseif ($token -eq '$NR' -or $token -eq 'NR') {
                    $fieldRefs += -2
                } elseif ($token -eq '$0') {
                    $fieldRefs += 0
                }
            }
        }

        $result.FieldRefs = $fieldRefs
    } elseif ($actionBlock -match '^\s*print\s*$') {
        # Bare print = print $0
        $result.Action = 'print'
        $result.FieldRefs = @(0)
    }

    return $result
}

function Execute-AwkPrint {
    param(
        [string[]]$Fields,
        [int[]]$FieldRefs,
        [string]$Line,
        [int]$NR,
        [int]$NF,
        [string]$OutputSeparator = ' '
    )

    if ($FieldRefs.Count -eq 0) {
        return $Line
    }

    $values = @()
    foreach ($ref in $FieldRefs) {
        if ($ref -eq 0) {
            $values += $Line
        } elseif ($ref -eq -1) {
            # $NF = number of fields
            $values += [string]$NF
        } elseif ($ref -eq -2) {
            # $NR = record number
            $values += [string]$NR
        } elseif ($ref -ge 1 -and $ref -le $Fields.Count) {
            $values += $Fields[$ref - 1]
        } else {
            # Out of range field = empty string (awk behavior)
            $values += ''
        }
    }

    return ($values -join $OutputSeparator)
}