function ps {
    <#
    .SYNOPSIS
        Linux-style ps for PowerShell.
    .DESCRIPTION
        Wraps Get-Process with GNU ps flag names. By default shows processes
        owned by the current user and outputs process objects for downstream
        piping. -a and -e show all processes. -f prints full-format text
        (PID, PPID, CMD, STAT, %CPU, %MEM, TIME, COMMAND). -u restricts to
        the current user (the default). -p selects specific PIDs. -o prints
        a custom format: a comma-separated list of field names such as
        'pid,ppid,cmd,%cpu,%mem,time,command' (pid, ppid, cmd, stat,
        %cpu, %mem, time, command and user are mapped; unknown fields
        print '?'). Pipeline input accepts PIDs (ints) or process objects.
    .EXAMPLE
        ps
    .EXAMPLE
        ps -a
    .EXAMPLE
        ps -f
    .EXAMPLE
        ps -p 1234
    .EXAMPLE
        1234 | ps
    .EXAMPLE
        ps -o pid,ppid,cmd,%cpu,%mem
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('a')]
        [switch]$All,

        [Alias('e')]
        [switch]$AllProcesses,

        [Alias('f')]
        [switch]$Full,

        [Alias('u')]
        [switch]$User,

        [Alias('p')]
        [int[]]$PidList,

        [Alias('o')]
        [string[]]$Format
    )

    begin {
        function Get-PsProcStatus {
            param([int]$Id)
            $info = [PSCustomObject]@{ PPID = 0; Uid = $null; State = '?' }
            if (-not $IsLinux) { return $info }
            $statusPath = "/proc/$Id/status"
            if (Test-Path -LiteralPath $statusPath) {
                foreach ($line in (Get-Content -LiteralPath $statusPath -ErrorAction SilentlyContinue)) {
                    if ($line -match '^PPid:\s*(\d+)' -and $info.PPID -eq 0) {
                        $info.PPID = [int]$Matches[1]
                    } elseif ($line -match '^Uid:\s*(\d+)' -and $null -eq $info.Uid) {
                        $info.Uid = [int]$Matches[1]
                    }
                }
            }
            $statPath = "/proc/$Id/stat"
            if (Test-Path -LiteralPath $statPath) {
                $raw = Get-Content -LiteralPath $statPath -Raw -ErrorAction SilentlyContinue
                # State is the first field after the closing paren of comm.
                if ($raw -match '\)\s*([A-Za-z])') { $info.State = $Matches[1] }
            }
            return $info
        }

        function Get-PsCurrentUid {
            if (-not $IsLinux) { return $null }
            foreach ($line in (Get-Content -LiteralPath '/proc/self/status' -ErrorAction SilentlyContinue)) {
                if ($line -match '^Uid:\s*(\d+)') { return [int]$Matches[1] }
            }
            return $null
        }

        function Get-PsTotalMemory {
            if (-not $IsLinux) { return 0 }
            foreach ($line in (Get-Content -LiteralPath '/proc/meminfo' -ErrorAction SilentlyContinue)) {
                if ($line -match '^MemTotal:\s*(\d+)\s*kB') { return [long]$Matches[1] * 1024 }
            }
            return 0
        }

        function Format-PsTime {
            param([double]$Seconds)
            if ($Seconds -lt 0) { $Seconds = 0 }
            $h = [int][math]::Floor($Seconds / 3600)
            $m = [int][math]::Floor(($Seconds % 3600) / 60)
            $s = [int][math]::Floor($Seconds % 60)
            return '{0:D2}:{1:D2}:{2:D2}' -f $h, $m, $s
        }

        function Get-PsCpuPercent {
            param([object]$Process)
            try {
                if ($null -eq $Process.CPU -or $null -eq $Process.StartTime) { return 0.0 }
                $elapsed = (Get-Date) - $Process.StartTime
                if ($elapsed.TotalSeconds -le 0) { return 0.0 }
                return [math]::Round(($Process.CPU / $elapsed.TotalSeconds) * 100, 1)
            } catch { return 0.0 }
        }

        function Get-PsMemPercent {
            param([object]$Process, [long]$TotalMemory)
            if ($TotalMemory -le 0 -or $null -eq $Process.WorkingSet64) { return 0.0 }
            return [math]::Round(($Process.WorkingSet64 / $TotalMemory) * 100, 1)
        }

        function Get-PsCommandLine {
            param([object]$Process)
            try {
                $path = $Process.MainModule.FileName
                if ($path) { return $path }
            } catch { }
            if ($IsLinux) {
                $cmdline = Get-Content -LiteralPath "/proc/$($Process.Id)/cmdline" -Raw -ErrorAction SilentlyContinue
                if ($cmdline) { return ($cmdline -replace "`0", ' ').Trim() }
            }
            return $Process.ProcessName
        }

        $pipedPids = [System.Collections.Generic.List[int]]::new()
    }

    process {
        if ($null -eq $InputObject) { return }
        if ($InputObject -is [int] -or $InputObject -is [long]) {
            $pipedPids.Add([int]$InputObject)
        } elseif ($InputObject -is [string] -and $InputObject -match '^\d+$') {
            $pipedPids.Add([int]$InputObject)
        } elseif ($InputObject.PSObject.Properties['Id'] -and $InputObject.PSObject.Properties['ProcessName']) {
            $pipedPids.Add([int]$InputObject.Id)
        }
    }

    end {
        $targetPids = $null
        if ($PidList -and $PidList.Count -gt 0) {
            $targetPids = @($PidList)
        } elseif ($pipedPids.Count -gt 0) {
            $targetPids = @($pipedPids)
        }

        if ($targetPids) {
            $procs = @(Get-Process -Id $targetPids -ErrorAction SilentlyContinue)
        } else {
            $procs = @(Get-Process -ErrorAction SilentlyContinue)
            # Default (and -u): current user's processes only. -a/-e: all.
            if (-not ($All -or $AllProcesses)) {
                $currentUid = Get-PsCurrentUid
                if ($null -ne $currentUid) {
                    $procs = @($procs | Where-Object {
                        $owner = (Get-PsProcStatus -Id $_.Id).Uid
                        $null -eq $owner -or $owner -eq $currentUid
                    })
                }
            }
        }
        $procs = @($procs | Sort-Object Id)

        if ($Format) {
            # -o pid,ppid binds as an array (unquoted commas); a quoted
            # 'pid,ppid' binds as one string. Normalize both to a field list.
            $fields = @()
            foreach ($token in $Format) {
                $fields += @($token -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
            }
            if ($fields.Count -eq 0) { return }
            $totalMemory = Get-PsTotalMemory
            Write-Output ($fields -join '  ')
            foreach ($proc in $procs) {
                $status = Get-PsProcStatus -Id $proc.Id
                $values = foreach ($field in $fields) {
                    switch ($field.ToLowerInvariant()) {
                        'pid'     { "$($proc.Id)" }
                        'ppid'    { "$($status.PPID)" }
                        'cmd'     { $proc.ProcessName }
                        'stat'    { $status.State }
                        '%cpu'    { Get-PsCpuPercent -Process $proc }
                        '%mem'    { Get-PsMemPercent -Process $proc -TotalMemory $totalMemory }
                        'time'    { Format-PsTime -Seconds ([double]($proc.CPU ?? 0)) }
                        'command' { Get-PsCommandLine -Process $proc }
                        'user'    { if ($null -ne $status.Uid) { "$($status.Uid)" } else { '?' } }
                        default   { '?' }
                    }
                }
                Write-Output ($values -join '  ')
            }
            return
        }

        if ($Full) {
            $totalMemory = Get-PsTotalMemory
            Write-Output 'PID PPID CMD STAT %CPU %MEM TIME COMMAND'
            foreach ($proc in $procs) {
                $status = Get-PsProcStatus -Id $proc.Id
                $cpuPct = Get-PsCpuPercent -Process $proc
                $memPct = Get-PsMemPercent -Process $proc -TotalMemory $totalMemory
                $time = Format-PsTime -Seconds ([double]($proc.CPU ?? 0))
                $command = Get-PsCommandLine -Process $proc
                Write-Output ('{0,6} {1,6} {2,-15} {3,-4} {4,5} {5,5} {6,8} {7}' -f $proc.Id, $status.PPID, $proc.ProcessName, $status.State, $cpuPct, $memPct, $time, $command)
            }
            return
        }

        # Default: pass process objects through for pipeline compatibility.
        $procs
    }
}
