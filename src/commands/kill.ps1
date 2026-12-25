function kill {
    <#
    .SYNOPSIS
        Linux-style kill for PowerShell.
    .DESCRIPTION
        Wraps Stop-Process with GNU kill flag names.
        Sends a signal to one or more processes by PID. Default signal is
        TERM (graceful); -9 / -SIGKILL forces the kill. No output by
        default; use -v to print each killed PID.
    .EXAMPLE
        kill 1234
    .EXAMPLE
        kill -9 1234
    .EXAMPLE
        kill -s KILL 1234
    .EXAMPLE
        kill -l
    .EXAMPLE
        kill -v 1234
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline, ValueFromRemainingArguments)]
        [string[]]$Pids,

        [Alias('9', 'SIGKILL')]
        [switch]$Force,

        [Alias('s')]
        [string]$Signal,

        [Alias('l')]
        [switch]$ListSignals,

        [Alias('v')]
        [switch]$VerboseOutput
    )

    begin {
        $listed = $false
        $force = $Force.IsPresent

        # Resolve -s <signal> to a force/graceful decision. Stop-Process has
        # no per-signal switch, so KILL (and -9) map to -Force and every
        # other known signal maps to a graceful (non-force) stop.
        $signalName = $null
        if ($Signal) {
            $signalName = $Signal.Trim().ToUpperInvariant()
            if ($signalName.StartsWith('SIG')) {
                $signalName = $signalName.Substring(3)
            }
            switch ($signalName) {
                '9' { $force = $true }
                'KILL' { $force = $true }
                { $_ -in @('1', 'HUP', '2', 'INT', '3', 'QUIT', '4', 'ILL', '5', 'TRAP',
                        '6', 'ABRT', '7', 'BUS', '8', 'FPE', '10', 'USR1', '11', 'SEGV',
                        '12', 'USR2', '13', 'PIPE', '14', 'ALRM', '15', 'TERM', '16', 'STKFLT',
                        '17', 'CHLD', '18', 'CONT', '19', 'STOP', '20', 'TSTP', '21', 'TTIN',
                        '22', 'TTOU', '23', 'URG', '24', 'XCPU', '25', 'XFSZ', '26', 'VTALRM',
                        '27', 'PROF', '28', 'WINCH', '29', 'IO', '30', 'PWR', '31', 'SYS') } { $force = $false }
                default {
                    $ex = [System.ArgumentException]::new("kill: unknown signal '$Signal'")
                    $err = [System.Management.Automation.ErrorRecord]::new($ex, 'KillUnknownSignal', 'InvalidArgument', $Signal)
                    $PSCmdlet.ThrowTerminatingError($err)
                }
            }
        }
    }

    process {
        if ($ListSignals) {
            if (-not $listed) {
                $listed = $true
                foreach ($name in @('HUP', 'INT', 'QUIT', 'ILL', 'TRAP', 'ABRT', 'BUS', 'FPE',
                        'KILL', 'USR1', 'SEGV', 'USR2', 'PIPE', 'ALRM', 'TERM', 'STKFLT',
                        'CHLD', 'CONT', 'STOP', 'TSTP', 'TTIN', 'TTOU', 'URG', 'XCPU',
                        'XFSZ', 'VTALRM', 'PROF', 'WINCH', 'IO', 'PWR', 'SYS')) {
                    Write-Output $name
                }
            }
            return
        }

        if (-not $Pids -or $Pids.Count -eq 0) {
            $ex = [System.ArgumentException]::new('kill: usage: kill [-s signal] pid...')
            $err = [System.Management.Automation.ErrorRecord]::new($ex, 'KillNoPid', 'InvalidArgument', $null)
            $PSCmdlet.ThrowTerminatingError($err)
        }

        foreach ($pidToken in $Pids) {
            # PowerShell does not bind -9 as a parameter (it stays a positional
            # string), so interpret -9 / -SIGKILL tokens here as force flags.
            if ($pidToken -eq '-9' -or $pidToken -eq '-SIGKILL') {
                $force = $true
                continue
            }

            $pidValue = 0
            if (-not [int]::TryParse($pidToken, [ref]$pidValue) -or $pidValue -le 0) {
                $ex = [System.ArgumentException]::new("kill: '$pidToken': invalid pid")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'KillInvalidPid', 'InvalidArgument', $pidToken)
                $PSCmdlet.ThrowTerminatingError($err)
            }

            $wasRunning = $null -ne (Get-Process -Id $pidValue -ErrorAction SilentlyContinue)
            try {
                Stop-Process -Id $pidValue -Force:$force -ErrorAction Stop
            } catch {
                # Process exited between the existence check and Stop-Process:
                # goal already achieved, not an error. A PID that never
                # existed still errors, matching Linux kill.
                if (-not $wasRunning) {
                    $ex = [System.Management.Automation.ErrorRecord]::new(
                        $_.Exception, 'KillNoSuchProcess', 'ObjectNotFound', $pidValue)
                    $PSCmdlet.ThrowTerminatingError($ex)
                }
            }

            if ($VerboseOutput) {
                Write-Output "killed $pidValue"
            }
        }
    }
}
