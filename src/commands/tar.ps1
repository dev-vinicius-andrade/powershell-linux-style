function tar {
    <#
    .SYNOPSIS
        Linux-style tar for PowerShell.
    .DESCRIPTION
        Delegates to the native tar executable (GNU tar on Linux/macOS, bsdtar on Windows 10+).
        Creates, lists and extracts archives with GNU tar flag names.
    .EXAMPLE
        tar -czf archive.tar.gz ./src
    .EXAMPLE
        tar -xf archive.tar.gz -C ./out
    .EXAMPLE
        tar -tf archive.tar.gz
    #>
    [CmdletBinding()]
    param(
        [Alias('c')]
        [switch]$Create,

        [Alias('x')]
        [switch]$Extract,

        [Alias('t')]
        [switch]$List,

        [Alias('z')]
        [switch]$Gzip,

        [Alias('v')]
        [switch]$VerboseOutput,

        [Alias('f')]
        [string]$ArchiveFile,

        # NOTE: no -C alias; PowerShell aliases are case-insensitive, so -C
        # would collide with the -c alias on -Create. Use -ChangeDir.
        [string]$ChangeDir,

        [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
        [string[]]$Path
    )

    # Resolve the native tar executable. Take only the first match:
    # Get-Command can return several (e.g. /usr/bin/tar and /bin/tar), and
    # $tarCmd.Source would then be an array that & joins into one bogus path.
    $tarCmd = Get-Command tar -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $tarCmd) {
        $ex = [System.Management.Automation.CommandNotFoundException]::new("tar: command not found. The native tar executable is required (built into Windows 10+ and most Linux distributions).")
        $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarBinaryNotFound', 'ObjectNotFound', 'tar')
        $PSCmdlet.ThrowTerminatingError($err)
    }
    $tarExe = $tarCmd.Source

    # Mutually exclusive modes
    $modes = @()
    if ($Create)  { $modes += 'create' }
    if ($Extract) { $modes += 'extract' }
    if ($List)    { $modes += 'list' }
    if ($modes.Count -gt 1) {
        $ex = [System.Management.Automation.PSInvalidOperationException]::new("tar: only one of -c (create), -x (extract) or -t (list) may be specified.")
        $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarModesMutuallyExclusive', 'InvalidOperation', $null)
        $PSCmdlet.ThrowTerminatingError($err)
    }

    if ($modes.Count -eq 0) {
        $ex = [System.Management.Automation.PSInvalidOperationException]::new("tar: one of -c (create), -x (extract) or -t (list) is required.")
        $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarModeRequired', 'InvalidOperation', $null)
        $PSCmdlet.ThrowTerminatingError($err)
    }

    if (-not $ArchiveFile) {
        $ex = [System.Management.Automation.ParameterBindingException]::new("tar: an archive file is required (-f <file>).")
        $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarArchiveFileRequired', 'InvalidArgument', $null)
        $PSCmdlet.ThrowTerminatingError($err)
    }

    $tarArgs = @()

    switch ($modes[0]) {
        'create' {
            if (-not $Path -or $Path.Count -eq 0) {
                $ex = [System.Management.Automation.PSInvalidOperationException]::new("tar: no source paths given. Provide one or more files or directories to archive.")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarSourceRequired', 'InvalidOperation', $null)
                $PSCmdlet.ThrowTerminatingError($err)
            }

            # Validate source paths exist before invoking tar
            foreach ($p in $Path) {
                $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($p)
                if (-not (Test-Path -LiteralPath $resolved)) {
                    $ex = [System.IO.FileNotFoundException]::new("tar: ${p}: No such file or directory")
                    $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarSourceNotFound', 'ObjectNotFound', $p)
                    $PSCmdlet.ThrowTerminatingError($err)
                }
            }

            if ($ChangeDir) {
                if (-not (Test-Path -LiteralPath $ChangeDir -PathType Container)) {
                    $ex = [System.IO.DirectoryNotFoundException]::new("tar: ${ChangeDir}: No such directory")
                    $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarChangeDirNotFound', 'ObjectNotFound', $ChangeDir)
                    $PSCmdlet.ThrowTerminatingError($err)
                }
                $tarArgs += @('-C', $ChangeDir)
            }

            $tarArgs += '-c'
            if ($Gzip)          { $tarArgs += '-z' }
            if ($VerboseOutput) { $tarArgs += '-v' }
            $tarArgs += @('-f', $ArchiveFile)
            $tarArgs += $Path
        }

        'extract' {
            if (-not (Test-Path -LiteralPath $ArchiveFile)) {
                $ex = [System.IO.FileNotFoundException]::new("tar: ${ArchiveFile}: No such file or directory")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarArchiveNotFound', 'ObjectNotFound', $ArchiveFile)
                $PSCmdlet.ThrowTerminatingError($err)
            }

            if ($ChangeDir) {
                if (-not (Test-Path -LiteralPath $ChangeDir)) {
                    New-Item -Path $ChangeDir -ItemType Directory -Force | Out-Null
                }
                $tarArgs += @('-C', $ChangeDir)
            }

            $tarArgs += '-x'
            if ($Gzip)          { $tarArgs += '-z' }
            if ($VerboseOutput) { $tarArgs += '-v' }
            $tarArgs += @('-f', $ArchiveFile)
        }

        'list' {
            if (-not (Test-Path -LiteralPath $ArchiveFile)) {
                $ex = [System.IO.FileNotFoundException]::new("tar: ${ArchiveFile}: No such file or directory")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarArchiveNotFound', 'ObjectNotFound', $ArchiveFile)
                $PSCmdlet.ThrowTerminatingError($err)
            }

            $tarArgs += '-t'
            if ($Gzip) { $tarArgs += '-z' }
            $tarArgs += @('-f', $ArchiveFile)
        }
    }

    # Invoke native tar; write stderr through, check exit code.
    # Clear LD_LIBRARY_PATH for the child: a host wrapper (e.g. a nix-wrapped
    # pwsh) may point it at a glibc that the system tar was not built
    # against, causing "undefined symbol: __pointer_chk_guard, version
    # GLIBC_PRIVATE" and exit 127. Restore the caller's value afterwards.
    $savedLdLibraryPath = $env:LD_LIBRARY_PATH
    try {
        $env:LD_LIBRARY_PATH = $null
        $stdout = & $tarExe @tarArgs 2>&1
        $exitCode = $LASTEXITCODE
    } finally {
        $env:LD_LIBRARY_PATH = $savedLdLibraryPath
    }

    if ($VerboseOutput -or ($modes[0] -eq 'list')) {
        foreach ($line in $stdout) {
            if ($line -is [System.Management.Automation.ErrorRecord]) {
                [Console]::Error.WriteLine($line.ToString())
            } else {
                $line
            }
        }
    } elseif ($stdout) {
        # Surface stderr output even in quiet mode
        foreach ($line in $stdout) {
            if ($line -is [System.Management.Automation.ErrorRecord]) {
                [Console]::Error.WriteLine($line.ToString())
            }
        }
    }

    if ($exitCode -ne 0) {
        $ex = [System.Management.Automation.ApplicationFailedException]::new("tar: exited with status $exitCode")
        $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TarNonZeroExit', 'OperationStopped', $null)
        $PSCmdlet.ThrowTerminatingError($err)
    }
}
