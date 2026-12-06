function sed {
    <#
    .SYNOPSIS
        Linux-style sed for PowerShell.
    .DESCRIPTION
        Implements a subset of GNU sed for stream text editing. Supports
        substitution (s///), delete (d), and print (p) commands with optional
        address prefixes (line numbers or /pattern/). Accepts pipeline input
        as strings or file paths.
    .EXAMPLE
        echo "hello world" | sed 's/world/universe/'
    .EXAMPLE
        sed -n '/error/p' logfile.txt
    .EXAMPLE
        Get-Content data.txt | sed -e 's/foo/bar/g' -e '/^#/d'
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('e')]
        [string[]]$Expression,

        [Alias('n')]
        [switch]$Quiet,

        [Alias('i')]
        [switch]$InPlace,

        [switch]$ExtendedRegexp
    )

    begin {
        if ($InPlace) {
            Write-Warning "sed: in-place editing (-i) is not yet supported; ignoring flag."
        }

        $script:pipelineStrings = [System.Collections.Generic.List[string]]::new()
        $script:pipelinePaths = [System.Collections.Generic.List[string]]::new()

        # If no -e expressions given, treat first positional arg as expression
        $script:expressions = [System.Collections.Generic.List[string]]::new()
        if ($Expression) {
            foreach ($expr in $Expression) { $script:expressions.Add($expr) }
        }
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
        # If no -e was provided, first positional arg is the expression
        if ($script:expressions.Count -eq 0 -and $Path -and $Path.Count -gt 0) {
            $script:expressions.Add($Path[0])
            $remainingPaths = @()
            for ($i = 1; $i -lt $Path.Count; $i++) {
                $remainingPaths += $Path[$i]
            }
            $Path = $remainingPaths
        }

        # Parse all expressions into structured command objects
        $parsedCommands = @()
        foreach ($expr in $script:expressions) {
            $cmd = ConvertFrom-SedExpression -Expression $expr
            if ($null -ne $cmd) {
                $parsedCommands += $cmd
            }
        }

        # Merge explicit Path parameter with pipeline paths
        $allPaths = [System.Collections.Generic.List[string]]::new()
        if ($Path) { foreach ($p in $Path) { $allPaths.Add($p) } }
        foreach ($p in $script:pipelinePaths) { $allPaths.Add($p) }

        # Collect all input lines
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
                if (-not (Test-Path -LiteralPath $filePath)) { continue }
                $content = Get-Content -LiteralPath $filePath -ErrorAction SilentlyContinue
                if ($null -eq $content) { continue }
                foreach ($line in $content) {
                    $allLines.Add($line)
                }
            }
        }

        # Process each line through all parsed commands
        $lineNum = 0
        foreach ($line in $allLines) {
            $lineNum++
            $currentLine = $line
            $deleted = $false
            $explicitPrint = $false

            foreach ($cmd in $parsedCommands) {
                # Check address match
                $matchesAddr = Test-SedAddress -Command $cmd -Line $currentLine -LineNum $lineNum
                if (-not $matchesAddr) { continue }

                switch ($cmd.Type) {
                    's' {
                        $currentLine = Invoke-SedSubstitute -Command $cmd -Line $currentLine
                    }
                    'd' {
                        $deleted = $true
                    }
                    'p' {
                        $explicitPrint = $true
                    }
                }

                if ($deleted) { break }
            }

            if ($deleted) { continue }

            if ($Quiet) {
                if ($explicitPrint) {
                    Write-Output $currentLine
                }
            } else {
                Write-Output $currentLine
            }
        }
    }
}

function ConvertFrom-SedExpression {
    param([string]$Expression)

    $expr = $Expression.Trim()
    if ([string]::IsNullOrEmpty($expr)) { return $null }

    $result = @{
        AddressType = $null
        AddressValue = $null
        Type = $null
        Pattern = $null
        Replacement = $null
        Flags = @()
    }

    # Extract optional address prefix
    $remaining = $expr

    # Line number address
    if ($remaining -match '^(\d+)(.*)$') {
        $result.AddressType = 'line'
        $result.AddressValue = [int]$Matches[1]
        $remaining = $Matches[2].TrimStart()
    }
    # Pattern address /regex/
    elseif ($remaining -match '^/([^/]*)/(.*)$') {
        $result.AddressType = 'pattern'
        $result.AddressValue = $Matches[1]
        $remaining = $Matches[2].TrimStart()
    }

    # Parse command character
    if ([string]::IsNullOrEmpty($remaining)) { return $null }

    $cmdChar = $remaining[0]
    $rest = if ($remaining.Length -gt 1) { $remaining.Substring(1) } else { '' }

    switch ($cmdChar) {
        's' {
            $result.Type = 's'
            # Parse s/pattern/replacement/flags
            if ($rest.Length -gt 0) {
                $delimiter = $rest[0]
                $parts = @()
                $current = ''
                $escaped = $false
                for ($i = 1; $i -lt $rest.Length; $i++) {
                    $ch = $rest[$i]
                    if ($escaped) {
                        $current += $ch
                        $escaped = $false
                    } elseif ($ch -eq '\') {
                        $escaped = $true
                        $current += $ch
                    } elseif ($ch -eq $delimiter) {
                        $parts += $current
                        $current = ''
                    } else {
                        $current += $ch
                    }
                }
                # After last delimiter, remaining is flags
                $parts += $current

                if ($parts.Count -ge 2) {
                    $result.Pattern = $parts[0]
                    $result.Replacement = $parts[1]
                    if ($parts.Count -ge 3) {
                        $flagStr = $parts[2]
                        if ($flagStr -match 'g') { $result.Flags += 'g' }
                        if ($flagStr -match 'i') { $result.Flags += 'i' }
                        if ($flagStr -match 'p') { $result.Flags += 'p' }
                    }
                }
            }
        }
        'd' {
            $result.Type = 'd'
        }
        'p' {
            $result.Type = 'p'
        }
        default {
            return $null
        }
    }

    return $result
}

function Test-SedAddress {
    param(
        [hashtable]$Command,
        [string]$Line,
        [int]$LineNum
    )

    if ($null -eq $Command.AddressType) {
        return $true  # No address means apply to all lines
    }

    switch ($Command.AddressType) {
        'line' {
            return $LineNum -eq $Command.AddressValue
        }
        'pattern' {
            try {
                return $Line -match $Command.AddressValue
            } catch {
                return $false
            }
        }
    }

    return $true
}

function Invoke-SedSubstitute {
    param(
        [hashtable]$Command,
        [string]$Line
    )

    $pattern = $Command.Pattern
    $replacement = $Command.Replacement
    $global = $Command.Flags -contains 'g'
    $caseInsensitive = $Command.Flags -contains 'i'

    if ([string]::IsNullOrEmpty($pattern)) { return $Line }

    try {
        $options = [System.Text.RegularExpressions.RegexOptions]::None
        if ($caseInsensitive) {
            $options = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
        }

        $regex = [regex]::new($pattern, $options)

        if ($global) {
            return $regex.Replace($Line, $replacement)
        } else {
            return $regex.Replace($Line, $replacement, 1)
        }
    } catch {
        # On regex error, return line unchanged
        return $Line
    }
}