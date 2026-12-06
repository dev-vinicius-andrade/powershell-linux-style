function cat {
    <#
    .SYNOPSIS
        Linux-style cat for PowerShell.
    .DESCRIPTION
        Wraps Get-Content with GNU cat flag names. Accepts pipeline input
        (strings or file paths) and outputs raw string lines by default for
        pipeline compatibility; display flags produce formatted text output.
    .EXAMPLE
        cat file.txt
    .EXAMPLE
        cat -n file.txt
    .EXAMPLE
        "hello" | cat -E
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('n')]
        [switch]$Number,

        [Alias('b')]
        [switch]$NumberNonblank,

        [Alias('s')]
        [switch]$SqueezeBlank,

        [switch]$ShowEnds,

        [switch]$ShowTabs,

        [switch]$ShowAll,

        [switch]$ShowNonprinting,

        [switch]$EndAndNonprint,

        [switch]$TabAndNonprint
    )

    begin {
        $script:pipelinePaths = [System.Collections.Generic.List[string]]::new()
        $script:pipelineStrings = [System.Collections.Generic.List[string]]::new()

        # Resolve composite flags: -A = -vET, -e = -vE, -t = -vT
        if ($ShowAll) {
            $ShowNonprinting = $true
            $ShowEnds = $true
            $ShowTabs = $true
        }
        if ($EndAndNonprint) {
            $ShowNonprinting = $true
            $ShowEnds = $true
        }
        if ($TabAndNonprint) {
            $ShowNonprinting = $true
            $ShowTabs = $true
        }

        # Determine if any display flag is active
        $script:displayMode = $Number -or $NumberNonblank -or $SqueezeBlank -or
                              $ShowEnds -or $ShowTabs -or $ShowNonprinting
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

        # Helper to format a single line according to active flags
        function Format-CatLine {
            param([string]$Line, [int]$LineNum, [bool]$IsBlank, [ref]$NonblankCounter)

            $formatted = $Line

            # -T: show tabs as ^I
            if ($ShowTabs) {
                $formatted = $formatted -replace "`t", '^I'
            }

            # -v: show non-printing characters (except tab and newline)
            if ($ShowNonprinting) {
                $chars = $formatted.ToCharArray()
                $sb = [System.Text.StringBuilder]::new()
                foreach ($ch in $chars) {
                    $code = [int]$ch
                    if ($code -lt 32 -and $code -ne 9) {
                        # Control chars: ^A through ^Z, ^[, ^\, ^], ^^, ^_
                        [void]$sb.Append('^')
                        [void]$sb.Append([char]($code + 64))
                    } elseif ($code -ge 127 -and $code -le 255) {
                        # High bytes: M-^X or M-X
                        if ($code -eq 127) {
                            [void]$sb.Append('^?')
                        } elseif ($code -lt 160) {
                            [void]$sb.Append('M-^')
                            [void]$sb.Append([char]($code - 128 + 64))
                        } else {
                            [void]$sb.Append('M-')
                            [void]$sb.Append([char]($code - 128))
                        }
                    } else {
                        [void]$sb.Append($ch)
                    }
                }
                $formatted = $sb.ToString()
            }

            # -E: show $ at end of line
            if ($ShowEnds) {
                $formatted = $formatted + '$'
            }

            # Line numbering: -n numbers all, -b numbers non-blank only
            if ($NumberNonblank) {
                if (-not $IsBlank) {
                    $NonblankCounter.Value++
                    $formatted = '{0,6}	{1}' -f $NonblankCounter.Value, $formatted
                } else {
                    $formatted = '      	{0}' -f $formatted
                }
            } elseif ($Number) {
                $formatted = '{0,6}	{1}' -f $LineNum, $formatted
            }

            return $formatted
        }

        # Process pipeline string input (no file paths)
        if ($script:pipelineStrings.Count -gt 0 -and $allPaths.Count -eq 0) {
            $lineNum = 0
            $nonblankCount = [ref]0
            $prevBlank = $false
            foreach ($str in $script:pipelineStrings) {
                $lines = $str -split "`n"
                foreach ($line in $lines) {
                    # Remove trailing CR if present
                    $line = $line.TrimEnd("`r")
                    $lineNum++
                    $isBlank = [string]::IsNullOrEmpty($line)

                    # -s: squeeze consecutive blank lines
                    if ($SqueezeBlank -and $isBlank) {
                        if ($prevBlank) { continue }
                        $prevBlank = $true
                    } else {
                        $prevBlank = $false
                    }

                    if ($script:displayMode) {
                        Format-CatLine -Line $line -LineNum $lineNum -IsBlank $isBlank -NonblankCounter $nonblankCount
                    } else {
                        $line
                    }
                }
            }
            return
        }

        # Process file paths
        $globalLineNum = 0
        $nonblankCount = [ref]0
        $prevBlank = $false

        foreach ($filePath in $allPaths) {
            if (-not (Test-Path -LiteralPath $filePath)) {
                continue
            }

            $content = Get-Content -LiteralPath $filePath -ErrorAction SilentlyContinue
            if ($null -eq $content) { continue }

            foreach ($line in $content) {
                $globalLineNum++
                $isBlank = [string]::IsNullOrEmpty($line)

                # -s: squeeze consecutive blank lines
                if ($SqueezeBlank -and $isBlank) {
                    if ($prevBlank) { continue }
                    $prevBlank = $true
                } else {
                    $prevBlank = $false
                }

                if ($script:displayMode) {
                    Format-CatLine -Line $line -LineNum $globalLineNum -IsBlank $isBlank -NonblankCounter $nonblankCount
                } else {
                    $line
                }
            }
        }
    }
}