BeforeAll {
    . "$PSScriptRoot/../../src/commands/kill.ps1"

    function Start-SleepProcess {
        # Clear LD_LIBRARY_PATH for the child: the pwsh wrapper in this
        # environment sets it to a nix glibc, which breaks native binaries
        # like /usr/bin/sleep (undefined __pointer_chk_guard), so they exit
        # instantly before kill can run.
        $savedLd = $env:LD_LIBRARY_PATH
        Remove-Item Env:LD_LIBRARY_PATH -ErrorAction SilentlyContinue
        try {
            $proc = Start-Process -FilePath 'sleep' -ArgumentList '30' -PassThru
        } finally {
            if ($null -ne $savedLd) { $env:LD_LIBRARY_PATH = $savedLd }
        }
        $script:procs += $proc
        return $proc
    }

    # Termination is asynchronous: poll until the process exits or timeout.
    function Wait-ProcessExit {
        param([Parameter(Mandatory)][System.Diagnostics.Process]$Proc, [int]$TimeoutMs = 2000)
        $deadline = [datetime]::UtcNow.AddMilliseconds($TimeoutMs)
        do {
            $Proc.Refresh()
            if ($Proc.HasExited) { return $true }
            Start-Sleep -Milliseconds 50
        } while ([datetime]::UtcNow -lt $deadline)
        $Proc.Refresh()
        return $Proc.HasExited
    }
}

Describe 'kill' {
    BeforeEach {
        $script:procs = @()
    }

    AfterEach {
        foreach ($proc in $script:procs) {
            if ($proc -and -not $proc.HasExited) {
                Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
            }
        }
    }

    It 'Kills a process by PID' {
        $proc = Start-SleepProcess
        kill $proc.Id
        Wait-ProcessExit $proc | Should -BeTrue
    }

    It '-9 force kills a process' {
        $proc = Start-SleepProcess
        kill -9 $proc.Id
        Wait-ProcessExit $proc | Should -BeTrue
    }

    It '-SIGKILL force kills a process' {
        $proc = Start-SleepProcess
        kill -SIGKILL $proc.Id
        Wait-ProcessExit $proc | Should -BeTrue
    }

    It '-l lists signal names' {
        $output = kill -l
        $joined = $output -join "`n"
        $joined | Should -Match 'TERM'
        $joined | Should -Match 'KILL'
        $joined | Should -Match 'INT'
        $joined | Should -Match 'HUP'
    }

    It '-v outputs the killed PID' {
        $proc = Start-SleepProcess
        $output = kill -v $proc.Id
        $output | Should -Match $proc.Id.ToString()
    }

    It 'Nonexistent PID produces error' {
        { kill 999999 } | Should -Throw
    }

    It 'Kills multiple PIDs at once' {
        $p1 = Start-SleepProcess
        $p2 = Start-SleepProcess
        kill $p1.Id $p2.Id
        Wait-ProcessExit $p1 | Should -BeTrue
        Wait-ProcessExit $p2 | Should -BeTrue
    }

    It 'Accepts pipeline input of PIDs' {
        $proc = Start-SleepProcess
        $proc.Id | kill
        Wait-ProcessExit $proc | Should -BeTrue
    }

    It 'Returns silently by default (no stdout)' {
        $proc = Start-SleepProcess
        $output = kill $proc.Id
        $output | Should -BeNullOrEmpty
    }

    It 'Kills a child process spawned in the test' {
        # Same LD_LIBRARY_PATH issue as Start-SleepProcess: native pwsh
        # binary dies instantly if it inherits the nix glibc path.
        $savedLd = $env:LD_LIBRARY_PATH
        Remove-Item Env:LD_LIBRARY_PATH -ErrorAction SilentlyContinue
        try {
            $child = Start-Process -FilePath (Join-Path $PSHOME 'pwsh') -ArgumentList '-NoProfile', '-Command', 'Start-Sleep -Seconds 30' -PassThru
        } finally {
            if ($null -ne $savedLd) { $env:LD_LIBRARY_PATH = $savedLd }
        }
        $script:procs += $child
        kill $child.Id
        Wait-ProcessExit $child | Should -BeTrue
    }

    It '-s TERM kills a process' {
        $proc = Start-SleepProcess
        kill -s TERM $proc.Id
        Wait-ProcessExit $proc | Should -BeTrue
    }

    It '-s KILL kills a process' {
        $proc = Start-SleepProcess
        kill -s KILL $proc.Id
        Wait-ProcessExit $proc | Should -BeTrue
    }

    It '-s INT kills a process' {
        $proc = Start-SleepProcess
        kill -s INT $proc.Id
        Wait-ProcessExit $proc | Should -BeTrue
    }

    It '-s HUP kills a process' {
        $proc = Start-SleepProcess
        kill -s HUP $proc.Id
        Wait-ProcessExit $proc | Should -BeTrue
    }

    It 'Unknown signal produces error' {
        $proc = Start-SleepProcess
        { kill -s BOGUS $proc.Id } | Should -Throw
    }

    It 'Invalid PID produces error' {
        { kill notapid } | Should -Throw
    }

    It 'No PID produces error' {
        { kill } | Should -Throw
    }
}
