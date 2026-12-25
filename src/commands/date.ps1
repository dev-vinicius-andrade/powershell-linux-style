function date {
    <#
    .SYNOPSIS
        Linux-style date for PowerShell.
    .DESCRIPTION
        Prints the current date and time, or a date parsed from -d / -r / -s.
        Default output is GNU-style: 'Mon Dec 24 21:00:00 UTC 2026'
        (weekday, month, day, time, zone, year).

        A positional argument is a format string, e.g. '+%Y-%m-%d'.
        Supported % codes: %Y %m %d %H %M %S %Z %z %A %B %e %T %F %s,
        plus %a %b %h %y %p %I %D %v %C %j %k %l %n %t %%. Unknown % codes
        pass through literally (e.g. %Q stays %Q).

        Pipeline input is treated as a date string to parse (like -d);
        a pipeline token starting with '+' or '%' is treated as a format.
    .EXAMPLE
        date
    .EXAMPLE
        date -d '2026-01-01 12:00:00'
    .EXAMPLE
        date -u
    .EXAMPLE
        date -I
    .EXAMPLE
        date -R
    .EXAMPLE
        date -r somefile
    .EXAMPLE
        date '+%Y-%m-%d'
    .EXAMPLE
        date -d '2026-01-01 12:00:00' '+%Y-%m-%d %H:%M:%S'
    .EXAMPLE
        date -s '2026-01-01 12:00:00'
    #>
    # Deliberately not an advanced function: PowerShell parameter binding
    # is case-insensitive and prefix-matches common parameters, so -R and
    # -r (and -I) cannot be bound as aliases. Positional tokens land in
    # $ArgsList, dash tokens in $args, pipeline items in $input; all are
    # parsed manually, case-sensitively, in process.
    param([string[]]$ArgsList)

    process {
        $utc = $false; $iso8601 = $false; $rfc2822 = $false
        $dateString = $null; $referenceFile = $null; $setDateString = $null
        $formatString = $null; $pipelineDate = $null
        $allTokens = @($args) + @($ArgsList) + @($input)
        for ($idx = 0; $idx -lt $allTokens.Count; $idx++) {
            $token = $allTokens[$idx]
            if ($null -eq $token -or $token -eq '') { continue }
            if ($token -eq '--') { continue }
            if ($token.StartsWith('-') -and $token.Length -ge 2 -and $token -match '^-[a-zA-Z]+$') {
                $chars = $token.Substring(1).ToCharArray()
                $consumedNext = $false
                $valueTaken = $false
                for ($ci = 0; $ci -lt $chars.Count; $ci++) {
                    $ch = $chars[$ci]
                    switch -CaseSensitive ($ch) {
                        'u' { $utc = $true }
                        'I' { $iso8601 = $true }
                        'R' { $rfc2822 = $true }
                        'd' {
                            if ($ci + 1 -lt $chars.Count) { $dateString = $token.Substring($ci + 2) }
                            elseif ($idx + 1 -lt $allTokens.Count) { $dateString = $allTokens[$idx + 1]; $consumedNext = $true }
                            else { Write-Error "date: option requires an argument -- 'd'"; return }
                            $valueTaken = $true
                        }
                        'r' {
                            if ($ci + 1 -lt $chars.Count) { $referenceFile = $token.Substring($ci + 2) }
                            elseif ($idx + 1 -lt $allTokens.Count) { $referenceFile = $allTokens[$idx + 1]; $consumedNext = $true }
                            else { Write-Error "date: option requires an argument -- 'r'"; return }
                            $valueTaken = $true
                        }
                        's' {
                            if ($ci + 1 -lt $chars.Count) { $setDateString = $token.Substring($ci + 2) }
                            elseif ($idx + 1 -lt $allTokens.Count) { $setDateString = $allTokens[$idx + 1]; $consumedNext = $true }
                            else { Write-Error "date: option requires an argument -- 's'"; return }
                            $valueTaken = $true
                        }
                        default { Write-Error "date: invalid option -- '$ch'"; return }
                    }
                    if ($valueTaken) { break }
                }
                if ($consumedNext) { $idx++ }
            } elseif ($token.StartsWith('+') -or $token.StartsWith('%')) {
                $formatString = $token.TrimStart('+')
            } else {
                $pipelineDate = $token
            }
        }

        # Resolve the target DateTime.
        $dt = $null
        if ($setDateString) {
            $parsed = [DateTime]::MinValue
            if (-not [DateTime]::TryParse($setDateString, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AssumeLocal, [ref]$parsed)) {
                if (-not [DateTime]::TryParse($setDateString, [ref]$parsed)) {
                    Write-Error "date: invalid date '$setDateString'"
                    return
                }
            }
            Write-Warning "date: setting the system time is not supported on all platforms; use Set-Date if available"
            if (Get-Command Set-Date -ErrorAction SilentlyContinue) {
                try { Set-Date -Date $parsed -ErrorAction Stop | Out-Null }
                catch { Write-Warning "date: Set-Date failed: $($_.Exception.Message)" }
            }
            return
        }

        if ($referenceFile) {
            if (-not (Test-Path -LiteralPath $referenceFile)) {
                Write-Error "date: cannot stat '$referenceFile': No such file or directory"
                return
            }
            $dt = (Get-Item -LiteralPath $referenceFile).LastWriteTime
        } elseif ($dateString) {
            $parsed = [DateTime]::MinValue
            if (-not [DateTime]::TryParse($dateString, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AssumeLocal, [ref]$parsed)) {
                if (-not [DateTime]::TryParse($dateString, [ref]$parsed)) {
                    Write-Error "date: invalid date '$dateString'"
                    return
                }
            }
            $dt = $parsed
        } elseif ($pipelineDate) {
            $parsed = [DateTime]::MinValue
            if (-not [DateTime]::TryParse($pipelineDate, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AssumeLocal, [ref]$parsed)) {
                if (-not [DateTime]::TryParse($pipelineDate, [ref]$parsed)) {
                    Write-Error "date: invalid date '$pipelineDate'"
                    return
                }
            }
            $dt = $parsed
        } else {
            $dt = Get-Date
        }

        if ($utc) {
            $dt = $dt.ToUniversalTime()
        }

        $inv = [System.Globalization.CultureInfo]::InvariantCulture

        function Get-ZoneAbbreviation {
            param([DateTime]$Value)
            if ($Value.Kind -eq [DateTimeKind]::Utc) { return 'UTC' }
            $offset = [System.TimeZoneInfo]::Local.GetUtcOffset($Value)
            if ($offset -eq [TimeSpan]::Zero) { return 'UTC' }
            return $Value.ToString('zzz', $inv)
        }

        function Get-OffsetString {
            param([DateTime]$Value, [bool]$WithColon)
            $offset = if ($Value.Kind -eq [DateTimeKind]::Utc) { [TimeSpan]::Zero } else { [System.TimeZoneInfo]::Local.GetUtcOffset($Value) }
            $sign = if ($offset -lt [TimeSpan]::Zero) { '-' } else { '+' }
            $abs = $offset.Duration()
            $hh = '{0:D2}' -f [int]$abs.Hours
            $mm = '{0:D2}' -f [int]$abs.Minutes
            if ($WithColon) { return "$sign$($hh):$mm" } else { return "$sign$($hh)$mm" }
        }

        if ($formatString) {
            # Translate GNU % codes to .NET format, flushing literal text
            # and custom codes (zone, epoch, space-padded day) directly.
            $result = [System.Text.StringBuilder]::new()
            $netFormat = [System.Text.StringBuilder]::new()
            $flushNet = {
                if ($netFormat.Length -gt 0) {
                    [void]$result.Append($dt.ToString($netFormat.ToString(), $inv))
                    [void]$netFormat.Clear()
                }
            }
            $i = 0
            while ($i -lt $formatString.Length) {
                $ch = $formatString[$i]
                if ($ch -ne '%') {
                    & $flushNet
                    [void]$result.Append($ch)
                    $i++
                    continue
                }
                if ($i + 1 -ge $formatString.Length) {
                    & $flushNet
                    [void]$result.Append('%')
                    break
                }
                $code = $formatString[$i + 1]
                switch -CaseSensitive ($code) {
                    'Y' { [void]$netFormat.Append('yyyy') }
                    'm' { [void]$netFormat.Append('MM') }
                    'd' { [void]$netFormat.Append('dd') }
                    'H' { [void]$netFormat.Append('HH') }
                    'M' { [void]$netFormat.Append('mm') }
                    'S' { [void]$netFormat.Append('ss') }
                    'A' { [void]$netFormat.Append('dddd') }
                    'B' { [void]$netFormat.Append('MMMM') }
                    'a' { [void]$netFormat.Append('ddd') }
                    'b' { [void]$netFormat.Append('MMM') }
                    'h' { [void]$netFormat.Append('MMM') }
                    'y' { [void]$netFormat.Append('yy') }
                    'p' { [void]$netFormat.Append('tt') }
                    'I' { [void]$netFormat.Append('hh') }
                    'T' { [void]$netFormat.Append('HH:mm:ss') }
                    'F' { [void]$netFormat.Append('yyyy-MM-dd') }
                    'D' { [void]$netFormat.Append('MM/dd/yy') }
                    'v' { [void]$netFormat.Append('ddd MMM dd yyyy') }
                    'Z' {
                        & $flushNet
                        [void]$result.Append((Get-ZoneAbbreviation -Value $dt))
                    }
                    'z' {
                        & $flushNet
                        [void]$result.Append((Get-OffsetString -Value $dt -WithColon $false))
                    }
                    'e' {
                        & $flushNet
                        [void]$result.Append(('{0,2}' -f $dt.Day))
                    }
                    's' {
                        & $flushNet
                        $epoch = [DateTime]::SpecifyKind([DateTime]::new(1970, 1, 1), [DateTimeKind]::Utc)
                        [void]$result.Append([long]($dt.ToUniversalTime() - $epoch).TotalSeconds)
                    }
                    'j' {
                        & $flushNet
                        [void]$result.Append(('{0:D3}' -f $dt.DayOfYear))
                    }
                    'C' {
                        & $flushNet
                        [void]$result.Append(('{0:D2}' -f [int]($dt.Year / 100)))
                    }
                    'k' {
                        & $flushNet
                        [void]$result.Append(('{0,2}' -f $dt.Hour))
                    }
                    'l' {
                        & $flushNet
                        $h12 = $dt.Hour % 12; if ($h12 -eq 0) { $h12 = 12 }
                        [void]$result.Append(('{0,2}' -f $h12))
                    }
                    'n' { & $flushNet; [void]$result.Append("`n") }
                    't' { & $flushNet; [void]$result.Append("`t") }
                    '%' { & $flushNet; [void]$result.Append('%') }
                    default {
                        & $flushNet
                        [void]$result.Append("%$code")
                    }
                }
                $i += 2
            }
            & $flushNet
            $result.ToString()
            return
        }

        if ($iso8601) {
            $dt.ToString('yyyy-MM-ddTHH:mm:sszzz', $inv)
            return
        }

        if ($rfc2822) {
            $base = $dt.ToString('ddd, dd MMM yyyy HH:mm:ss', $inv)
            "$base $(Get-OffsetString -Value $dt -WithColon $false)"
            return
        }

        # Default: 'Mon Dec 24 21:00:00 UTC 2026'
        $base = $dt.ToString('ddd MMM d HH:mm:ss', $inv)
        "$base $(Get-ZoneAbbreviation -Value $dt) $($dt.Year)"
    }
}
