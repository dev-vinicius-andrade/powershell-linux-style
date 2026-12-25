function uptime {
    <#
    .SYNOPSIS
        Linux-style uptime for PowerShell.
    .DESCRIPTION
        Prints how long the system has been up. By default the total uptime
        is printed as a whole number of seconds. -p prints a pretty
        duration prefixed with "up " (e.g. 'up 2 hours, 15 minutes'),
        -h prints the same duration in human-readable form without the
        prefix, and -s prints the boot time as an ISO 8601 timestamp.

        On Windows the boot time comes from Win32_OperatingSystem
        LastBootUpTime (via System.Management.ManagementObjectSearcher),
        falling back to [System.Environment]::TickCount64. On Linux the
        uptime is read from /proc/uptime, falling back to TickCount64.

        If more than one flag is given, -s takes precedence over -p,
        which takes precedence over -h. Pipeline input is accepted and
        ignored; the result is printed once.
    .EXAMPLE
        uptime
    .EXAMPLE
        uptime -p
    .EXAMPLE
        uptime -s
    .EXAMPLE
        uptime -h
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        $InputObject,

        [Alias('p')]
        [switch]$Pretty,

        [Alias('s')]
        [switch]$Since,

        [Alias('h')]
        [switch]$HumanReadable
    )

    begin {
        # Resolve uptime (TimeSpan) and boot time (DateTime) once, so
        # piped input does not cause repeated output.
        $uptime = $null
        $bootTime = $null

        $isWinPlatform = $false
        if ($null -ne $IsWindows) { $isWinPlatform = $IsWindows }

        if ($isWinPlatform) {
            try {
                $searcher = New-Object System.Management.ManagementObjectSearcher(
                    'SELECT LastBootUpTime FROM Win32_OperatingSystem')
                $collection = $searcher.Get()
                if ($collection.Count -gt 0) {
                    $value = $collection.Item(0).Properties['LastBootUpTime'].Value
                    if ($value) {
                        $bootTime = [System.Management.ManagementDateTimeConverter]::ToDateTime([string]$value)
                        $uptime = (Get-Date) - $bootTime
                    }
                }
            } catch {
                # Fall through to TickCount64 below.
            }
        }

        if ($null -eq $uptime -and (Test-Path -LiteralPath '/proc/uptime')) {
            try {
                $firstLine = Get-Content -LiteralPath '/proc/uptime' -TotalCount 1 -ErrorAction Stop |
                    Select-Object -First 1
                $seconds = [double]($firstLine -split '\s+')[0]
                $uptime = [TimeSpan]::FromSeconds($seconds)
            } catch {
                $uptime = $null
            }
        }

        if ($null -eq $uptime) {
            try {
                $uptime = [TimeSpan]::FromMilliseconds([System.Environment]::TickCount64)
            } catch {
                $uptime = $null
            }
        }

        if ($null -ne $uptime -and $null -eq $bootTime) {
            $bootTime = (Get-Date) - $uptime
        }
    }

    process {
        # Input is intentionally ignored (uptime takes no arguments).
    }

    end {
        if ($null -eq $uptime) {
            Write-Error 'uptime: unable to determine system uptime'
            return
        }

        $inv = [System.Globalization.CultureInfo]::InvariantCulture

        function Format-UptimeParts {
            param(
                [TimeSpan]$Duration,
                [bool]$IncludeSeconds
            )
            $parts = [System.Collections.Generic.List[string]]::new()
            $days = [int][Math]::Floor($Duration.TotalDays)
            $hours = $Duration.Hours
            $minutes = $Duration.Minutes
            $seconds = $Duration.Seconds
            if ($days -gt 0) { $parts.Add(('{0} {1}' -f $days, $(if ($days -eq 1) { 'day' } else { 'days' }))) }
            if ($hours -gt 0) { $parts.Add(('{0} {1}' -f $hours, $(if ($hours -eq 1) { 'hour' } else { 'hours' }))) }
            if ($minutes -gt 0) { $parts.Add(('{0} {1}' -f $minutes, $(if ($minutes -eq 1) { 'minute' } else { 'minutes' }))) }
            if ($IncludeSeconds -and $seconds -gt 0) {
                $parts.Add(('{0} {1}' -f $seconds, $(if ($seconds -eq 1) { 'second' } else { 'seconds' })))
            }
            return $parts
        }

        if ($Since) {
            $bootTime.ToString('yyyy-MM-ddTHH:mm:sszzz', $inv)
            return
        }

        if ($Pretty) {
            $parts = @(Format-UptimeParts -Duration $uptime -IncludeSeconds $false)
            if ($parts.Count -eq 0) { $parts = @('0 minutes') }
            "up $($parts -join ', ')"
            return
        }

        if ($HumanReadable) {
            $parts = @(Format-UptimeParts -Duration $uptime -IncludeSeconds $true)
            if ($parts.Count -eq 0) { $parts = @('0 seconds') }
            $parts -join ', '
            return
        }

        # Default: total uptime in whole seconds, as a string.
        ([long][Math]::Floor($uptime.TotalSeconds)).ToString($inv)
    }
}
