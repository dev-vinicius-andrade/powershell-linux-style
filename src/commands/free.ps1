function free {
    <#
    .SYNOPSIS
        Linux-style free for PowerShell.
    .DESCRIPTION
        Reports total, used, free, shared, buff/cache and available memory
        as a formatted text table, like GNU free. Output is always text
        lines (header, Mem row, Swap row), never objects, because GNU
        free always prints a table.

        On Linux memory is read from /proc/meminfo (values in kB). On
        Windows it comes from Get-CimInstance Win32_OperatingSystem
        (TotalVisibleMemorySize / FreePhysicalMemory, in KB) and
        Win32_ComputerSystem (TotalPhysicalMemory), with swap from
        Win32_PageFileUsage. Windows has no shared or buff/cache
        figures, so those are reported as 0 and available is the free
        physical memory.

        Units: default and -k are KiB, -b bytes, -m MiB, -g GiB.
        -h prints human-readable values (Ki/Mi/Gi/Ti, one decimal).
        When several unit flags are given, the last one wins.
        -s <interval> is accepted but repetition is not supported:
        a warning is written and the table is printed once.
        -t adds a Total row summing the Mem and Swap rows.

        Flags are parsed manually so bundled flags (-ht, -s2) and the
        last-unit-wins rule work. Pipeline input is accepted and ignored;
        the table is printed once.
    .EXAMPLE
        free
    .EXAMPLE
        free -h
    .EXAMPLE
        free -m -t
    .EXAMPLE
        free -s 2
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        $InputObject,

        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Rest
    )

    begin {
        # Parse flags manually: preserves order (last unit flag wins) and
        # handles -s consuming a value, including the attached -s2 form.
        $unit = 'k'          # default: KiB, like GNU free
        $showTotal = $false
        $interval = $null
        $parseError = $false

        $tokens = [System.Collections.Generic.List[string]]::new()
        if ($Rest) { $tokens.AddRange([string[]]$Rest) }

        for ($i = 0; $i -lt $tokens.Count; $i++) {
            $token = $tokens[$i]
            if ($token -match '^-[a-zA-Z]' -and $token.Length -ge 2) {
                $chars = $token.Substring(1).ToCharArray()
                $j = 0
                while ($j -lt $chars.Count) {
                    $ch = [string]$chars[$j]
                    switch -CaseSensitive ($ch) {
                        'h' { $unit = 'h' }
                        'b' { $unit = 'b' }
                        'k' { $unit = 'k' }
                        'm' { $unit = 'm' }
                        'g' { $unit = 'g' }
                        't' { $showTotal = $true }
                        's' {
                            $value = $null
                            if ($j + 1 -lt $chars.Count) {
                                $value = -join $chars[($j + 1)..($chars.Count - 1)]
                                $value = $value -replace '^=', ''
                            } elseif ($i + 1 -lt $tokens.Count) {
                                $value = $tokens[$i + 1]
                                $i++
                            } else {
                                Write-Error "free: option requires an argument -- 's'"
                                $parseError = $true
                            }
                            if ($value -ne $null) {
                                $parsed = 0.0
                                if (-not [double]::TryParse($value, [System.Globalization.NumberStyles]::Float,
                                        [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed) -or $parsed -le 0) {
                                    Write-Error "free: invalid interval: '$value'"
                                    $parseError = $true
                                } else {
                                    $interval = $parsed
                                }
                            }
                            $j = $chars.Count
                        }
                        default {
                            Write-Error "free: invalid option -- '$ch'"
                            $parseError = $true
                        }
                    }
                    $j++
                }
            } else {
                Write-Error "free: extra operand '$token'"
                $parseError = $true
            }
        }

        function Format-FreeValue {
            param([long]$Bytes, [string]$Unit)
            switch ($Unit) {
                'b' { return "$Bytes" }
                'k' { return "$([long]($Bytes / 1KB))" }
                'm' { return "$([long]($Bytes / 1MB))" }
                'g' { return "$([long]($Bytes / 1GB))" }
                'h' {
                    if ($Bytes -ge 1TB) { return '{0:F1}Ti' -f ($Bytes / 1TB) }
                    if ($Bytes -ge 1GB) { return '{0:F1}Gi' -f ($Bytes / 1GB) }
                    if ($Bytes -ge 1MB) { return '{0:F1}Mi' -f ($Bytes / 1MB) }
                    if ($Bytes -ge 1KB) { return '{0:F1}Ki' -f ($Bytes / 1KB) }
                    return "$Bytes"
                }
            }
            return "$Bytes"
        }

        function Get-FreeMeminfo {
            $info = @{}
            foreach ($line in Get-Content -LiteralPath '/proc/meminfo' -ErrorAction Stop) {
                if ($line -match '^([A-Za-z_]+):\s+(\d+)\s+kB') {
                    $info[$Matches[1]] = [long]$Matches[2] * 1024
                }
            }
            $total = $info['MemTotal'] ?? 0
            $free = $info['MemFree'] ?? 0
            $available = $info['MemAvailable'] ?? $free
            $buffCache = ($info['Buffers'] ?? 0) + ($info['Cached'] ?? 0)
            $shared = $info['Shmem'] ?? 0
            $used = $total - $free - $buffCache
            if ($used -lt 0) { $used = 0 }
            $swapTotal = $info['SwapTotal'] ?? 0
            $swapFree = $info['SwapFree'] ?? 0
            $swapUsed = $swapTotal - $swapFree
            if ($swapUsed -lt 0) { $swapUsed = 0 }
            return [PSCustomObject]@{
                MemTotal = $total; MemUsed = $used; MemFree = $free
                MemShared = $shared; MemBuffCache = $buffCache; MemAvailable = $available
                SwapTotal = $swapTotal; SwapUsed = $swapUsed; SwapFree = $swapFree
            }
        }

        function Get-FreeWindows {
            $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
            $total = [long]$os.TotalVisibleMemorySize * 1024
            $free = [long]$os.FreePhysicalMemory * 1024
            try {
                $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
                if ($cs.TotalPhysicalMemory -and [long]$cs.TotalPhysicalMemory -gt 0) {
                    $total = [long]$cs.TotalPhysicalMemory
                }
            } catch { }
            $used = $total - $free
            if ($used -lt 0) { $used = 0 }
            $swapTotal = 0; $swapUsed = 0; $swapFree = 0
            try {
                $pages = @(Get-CimInstance -ClassName Win32_PageFileUsage -ErrorAction Stop)
                foreach ($page in $pages) {
                    $swapTotal += [long]$page.AllocatedBaseSize * 1024
                    $swapUsed += [long]$page.CurrentUsage * 1024
                }
                $swapFree = $swapTotal - $swapUsed
                if ($swapFree -lt 0) { $swapFree = 0 }
            } catch { }
            return [PSCustomObject]@{
                MemTotal = $total; MemUsed = $used; MemFree = $free
                MemShared = 0L; MemBuffCache = 0L; MemAvailable = $free
                SwapTotal = $swapTotal; SwapUsed = $swapUsed; SwapFree = $swapFree
            }
        }
    }

    process {
        # Pipeline input is intentionally ignored; the table prints once in end.
    }

    end {
        if ($parseError) { return }

        if ($null -ne $interval) {
            Write-Warning 'free: -s interval is not supported; showing the table once'
        }

        $data = $null
        if ($IsLinux -and (Test-Path -LiteralPath '/proc/meminfo')) {
            try { $data = Get-FreeMeminfo } catch { $data = $null }
        }
        if ($null -eq $data -and $IsWindows) {
            try { $data = Get-FreeWindows } catch { $data = $null }
        }
        if ($null -eq $data) {
            Write-Error 'free: unable to determine memory usage'
            return
        }

        $header = '{0,-7}{1,7} {2,7} {3,7} {4,7} {5,7} {6,7}' -f '', 'total', 'used', 'free', 'shared', 'buff/cache', 'available'
        Write-Output $header

        $memRow = '{0,-7}{1,7} {2,7} {3,7} {4,7} {5,7} {6,7}' -f 'Mem:',
            (Format-FreeValue -Bytes $data.MemTotal -Unit $unit),
            (Format-FreeValue -Bytes $data.MemUsed -Unit $unit),
            (Format-FreeValue -Bytes $data.MemFree -Unit $unit),
            (Format-FreeValue -Bytes $data.MemShared -Unit $unit),
            (Format-FreeValue -Bytes $data.MemBuffCache -Unit $unit),
            (Format-FreeValue -Bytes $data.MemAvailable -Unit $unit)
        Write-Output $memRow

        $swapRow = '{0,-7}{1,7} {2,7} {3,7}' -f 'Swap:',
            (Format-FreeValue -Bytes $data.SwapTotal -Unit $unit),
            (Format-FreeValue -Bytes $data.SwapUsed -Unit $unit),
            (Format-FreeValue -Bytes $data.SwapFree -Unit $unit)
        Write-Output $swapRow

        if ($showTotal) {
            $totalRow = '{0,-7}{1,7} {2,7} {3,7} {4,7} {5,7} {6,7}' -f 'Total:',
                (Format-FreeValue -Bytes ($data.MemTotal + $data.SwapTotal) -Unit $unit),
                (Format-FreeValue -Bytes ($data.MemUsed + $data.SwapUsed) -Unit $unit),
                (Format-FreeValue -Bytes ($data.MemFree + $data.SwapFree) -Unit $unit),
                (Format-FreeValue -Bytes $data.MemShared -Unit $unit),
                (Format-FreeValue -Bytes $data.MemBuffCache -Unit $unit),
                (Format-FreeValue -Bytes ($data.MemAvailable + $data.SwapFree) -Unit $unit)
            Write-Output $totalRow
        }
    }
}
