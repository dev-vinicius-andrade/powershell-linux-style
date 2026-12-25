function ping {
    <#
    .SYNOPSIS
        Linux-style ping for PowerShell.
    .DESCRIPTION
        Wraps Test-Connection with GNU ping flag names.
        Sends ICMP echo requests to a host and prints Linux-style
        reply lines plus a statistics summary.
        On Linux, Test-Connection shells out to the system ping utility,
        so iputils-ping must be installed.
    .EXAMPLE
        ping localhost
    .EXAMPLE
        ping -c 1 localhost
    .EXAMPLE
        ping -c 2 -i 2 -s 64 example.com
    .EXAMPLE
        ping -t localhost
        # -t is not implemented: warns and sends a single batch.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline, Mandatory = $true)]
        [string]$Target,

        [Alias('c')]
        [ValidateRange(1, 10000)]
        [int]$Count = 4,

        [Alias('i')]
        [ValidateRange(0, 3600)]
        [int]$Interval = 1,

        [Alias('s')]
        [ValidateRange(0, 65500)]
        [int]$Size = 32,

        [Alias('t')]
        [switch]$Continuous
    )

    process {
        if ([string]::IsNullOrWhiteSpace($Target)) {
            return
        }

        if ($Continuous) {
            Write-Warning "-t (continuous) is not implemented; sending a single batch of $Count ping(s) to $Target."
        }

        "PING $Target ($Size byte(s) data)"

        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        $results = @()
        try {
            $results = @(Test-Connection -TargetName $Target -Count $Count -Delay $Interval -BufferSize $Size -ErrorAction SilentlyContinue)
        } catch {
            $results = @()
            Write-Error "ping: ${Target}: $($_.Exception.Message)"
        }
        $stopwatch.Stop()
        $elapsedMs = [long]$stopwatch.ElapsedMilliseconds

        $received = 0
        $responseTimes = @()
        foreach ($result in $results) {
            $isSuccess = $true
            if ($null -ne $result.Status -and $result.Status -ne 'Success') {
                $isSuccess = $false
            }
            if ($isSuccess) {
                $received++
                $bytes = if ($null -ne $result.BufferSize) { $result.BufferSize } else { $Size }
                $ms = if ($null -ne $result.ResponseTime) { $result.ResponseTime } else { 0 }
                $responseTimes += [double]$ms
                $address = if ($null -ne $result.Address) { $result.Address } else { $Target }
                "Reply from ${address}: bytes=$bytes time=$ms ms"
            } else {
                "Request timed out."
            }
        }

        if ($results.Count -eq 0) {
            Write-Error "ping: ${Target}: Name or service not known"
        }

        $sent = $Count
        $lost = $sent - $received
        if ($lost -lt 0) { $lost = 0 }
        $lossPercent = if ($sent -gt 0) { [math]::Round(100.0 * $lost / $sent, 1) } else { 100.0 }

        ""
        "--- $Target ping statistics ---"
        "$sent packets transmitted, $received received, $lossPercent% packet loss, time ${elapsedMs}ms"
        if ($responseTimes.Count -gt 0) {
            $min = ($responseTimes | Measure-Object -Minimum).Minimum
            $max = ($responseTimes | Measure-Object -Maximum).Maximum
            $avg = ($responseTimes | Measure-Object -Average).Average
            "rtt min/avg/max = $min/$avg/$max ms"
        }

        $global:LASTEXITCODE = if ($received -gt 0) { 0 } else { 1 }
    }
}
