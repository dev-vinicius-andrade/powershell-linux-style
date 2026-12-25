function seq {
    <#
    .SYNOPSIS
        Linux-style seq for PowerShell.
    .DESCRIPTION
        Prints a numeric sequence. Forms: seq LAST, seq FIRST LAST,
        seq FIRST INCREMENT LAST. Outputs numbers as strings, one per line
        (or joined by the separator). Accepts pipeline input: piped values
        are treated as additional positional arguments, e.g. `1, 5 | seq`.
    .PARAMETER Numbers
        Positional arguments: LAST, or FIRST LAST, or FIRST INCREMENT LAST.
    .PARAMETER Format
        printf-style format used to print each number, e.g. '%.2f' or '%05d'.
        Alias: -f
    .PARAMETER Separator
        Separator between numbers. Default is a newline (one number per
        line). Alias: -s
    .PARAMETER PadWidth
        Pad numbers with leading zeros to the width of the last number.
        Alias: -w
    .EXAMPLE
        seq 5
    .EXAMPLE
        seq 1 2 10
    .EXAMPLE
        seq -f '%.2f' 1 0.5 2
    .EXAMPLE
        seq -s ',' 1 3
    .EXAMPLE
        seq -w 1 100
    .EXAMPLE
        1, 5 | seq
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Numbers,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('f')]
        [string]$Format,

        [Alias('s')]
        [string]$Separator = "`n",

        [Alias('w')]
        [switch]$PadWidth
    )

    begin {
        $pipelineArgs = [System.Collections.Generic.List[string]]::new()
    }

    process {
        if ($null -ne $InputObject) {
            $pipelineArgs.Add([string]$InputObject)
        }
    }

    end {
        $allArgs = @($Numbers | Where-Object { $null -ne $_ }) + @($pipelineArgs)

        if ($allArgs.Count -eq 0) {
            Write-Error 'seq: missing operand'
            return
        }
        if ($allArgs.Count -gt 3) {
            Write-Error 'seq: too many arguments'
            return
        }

        $culture = [System.Globalization.CultureInfo]::InvariantCulture
        $values = [System.Collections.Generic.List[double]]::new()
        foreach ($arg in $allArgs) {
            $parsed = 0.0
            if (-not [double]::TryParse($arg, [System.Globalization.NumberStyles]::Float, $culture, [ref]$parsed)) {
                Write-Error "seq: invalid number: '$arg'"
                return
            }
            $values.Add($parsed)
        }

        if ($values.Count -eq 1) {
            $first = 1.0
            $increment = 1.0
            $last = $values[0]
        } elseif ($values.Count -eq 2) {
            $first = $values[0]
            $last = $values[1]
            $increment = if ($first -gt $last) { -1.0 } else { 1.0 }
        } else {
            $first = $values[0]
            $increment = $values[1]
            $last = $values[2]
        }

        if ($increment -eq 0.0) {
            Write-Error 'seq: increment must not be zero'
            return
        }

        # Translate a printf-style format (e.g. '%.2f', '%05d') to a .NET
        # format string, since PowerShell's -f operator does not accept
        # printf conversions.
        $dotNetFormat = $null
        if ($Format) {
            $dotNetFormat = $Format -replace '%%', '%'
            $dotNetFormat = [regex]::Replace($dotNetFormat, '%([-+ #0]*)(\d*)(?:\.(\d+))?([diufFeEgGxX])', {
                param($m)
                $flags = $m.Groups[1].Value
                $width = $m.Groups[2].Value
                $precision = $m.Groups[3].Value
                $conv = $m.Groups[4].Value.ToLowerInvariant()
                $leftAlign = $flags.Contains('-')
                $zeroPad = $flags.Contains('0')
                $align = ''
                if ($width) {
                    $align = if ($leftAlign) { "-$width" } else { $width }
                }
                $spec = ''
                switch ($conv) {
                    { $_ -in 'd', 'i', 'u' } {
                        if ($precision) {
                            $spec = "D$precision"
                        } elseif ($zeroPad -and $width) {
                            $spec = "D$width"
                        } else {
                            $spec = 'D0'
                        }
                    }
                    { $_ -in 'f', 'e', 'g' } {
                        $prec = if ($precision) { [int]$precision } else { 6 }
                        if ($conv -eq 'f') {
                            $spec = '0.' + ('0' * $prec)
                            if ($zeroPad -and $width) {
                                $spec = ('0' * ($width - $prec - 1)) + '.' + ('0' * $prec)
                            }
                        } elseif ($conv -eq 'e') {
                            $spec = 'E' + $prec
                        } else {
                            $spec = 'G' + $prec
                        }
                    }
                    default { $spec = 'G' }
                }
                if ($align) { '{0,' + $align + ':' + $spec + '}' } else { '{0:' + $spec + '}' }
            })
            if ($dotNetFormat -notmatch '\{0') {
                Write-Error "seq: invalid format: '$Format'"
                return
            }
        }

        function Format-SeqValue {
            param([double]$Value)
            if ($dotNetFormat) {
                if ($dotNetFormat -match '\{0[^}]*:[^}]*D\d*\}') {
                    return [string]::Format($culture, $dotNetFormat, [long]$Value)
                }
                return [string]::Format($culture, $dotNetFormat, $Value)
            }
            if ([Math]::Abs($Value - [Math]::Round($Value)) -lt 1e-9) {
                return [string]::Format($culture, '{0:0}', [long]$Value)
            }
            return [string]::Format($culture, '{0:0.###############}', $Value)
        }

        $count = 0
        if ($increment -gt 0 -and $first -le $last) {
            $count = [int][Math]::Floor((($last - $first) / $increment) + 1e-9) + 1
        } elseif ($increment -lt 0 -and $first -ge $last) {
            $count = [int][Math]::Floor((($first - $last) / (-$increment)) + 1e-9) + 1
        }

        $formatted = [System.Collections.Generic.List[string]]::new()
        for ($i = 0; $i -lt $count; $i++) {
            $formatted.Add((Format-SeqValue -Value ($first + ($i * $increment))))
        }

        if ($PadWidth -and $formatted.Count -gt 0) {
            $width = (Format-SeqValue -Value $last).Length
            for ($i = 0; $i -lt $formatted.Count; $i++) {
                if ($formatted[$i] -match '^(-?)(\d+)$') {
                    $sign = $Matches[1]
                    $digits = $Matches[2]
                    $target = $width - $sign.Length
                    if ($digits.Length -lt $target) {
                        $digits = ('0' * ($target - $digits.Length)) + $digits
                    }
                    $formatted[$i] = "$sign$digits"
                }
            }
        }

        if ($Separator -eq "`n") {
            foreach ($line in $formatted) { Write-Output $line }
        } else {
            Write-Output ($formatted -join $Separator)
        }
    }
}
