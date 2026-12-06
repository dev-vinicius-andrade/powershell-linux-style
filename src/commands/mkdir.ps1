function mkdir {
    <#
    .SYNOPSIS
        Linux-style mkdir for PowerShell.
    .DESCRIPTION
        Wraps New-Item -ItemType Directory with GNU mkdir flag names.
        Creates directories with optional parent creation and verbose output.
        Returns silently by default; outputs created paths with -v.
    .EXAMPLE
        mkdir newdir
    .EXAMPLE
        mkdir -p /tmp/a/b/c
    .EXAMPLE
        mkdir -v dir1 dir2 dir3
    .EXAMPLE
        mkdir -m 755 mydir
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Alias('p')]
        [switch]$Parents,

        [Alias('v')]
        [switch]$VerboseOutput,

        [Alias('m')]
        [string]$Mode
    )

    process {
        foreach ($p in $Path) {
            $resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($p)
            $exists = Test-Path -LiteralPath $resolvedPath

            if ($exists) {
                if ($Parents) {
                    # With -p, existing directory is not an error
                    continue
                } else {
                    $ex = [System.IO.IOException]::new("mkdir: cannot create directory '$p': File exists")
                    $err = [System.Management.Automation.ErrorRecord]::new($ex, 'MkdirDirectoryExists', 'ResourceExists', $p)
                    $PSCmdlet.ThrowTerminatingError($err)
                }
            }

            if (-not $Parents) {
                # Without -p, parent must exist
                $parentDir = Split-Path -Path $resolvedPath -Parent
                if ($parentDir -and -not (Test-Path -LiteralPath $parentDir)) {
                    $ex = [System.IO.DirectoryNotFoundException]::new("mkdir: cannot create directory '$p': No such file or directory")
                    $err = [System.Management.Automation.ErrorRecord]::new($ex, 'MkdirParentNotFound', 'ObjectNotFound', $p)
                    $PSCmdlet.ThrowTerminatingError($err)
                }
            }

            # Handle -m mode warning
            if ($Mode) {
                Write-Warning "mkdir: -m option is not fully supported on this platform; permissions may not be set as expected."
            }

            try {
                if ($Parents) {
                    # Create full path including parents
                    $item = New-Item -Path $resolvedPath -ItemType Directory -Force -ErrorAction Stop
                } else {
                    $item = New-Item -Path $resolvedPath -ItemType Directory -ErrorAction Stop
                }

                if ($VerboseOutput) {
                    Write-Output "mkdir: created directory '$resolvedPath'"
                }
            } catch {
                $ex = [System.IO.IOException]::new("mkdir: cannot create directory '$p': $($_.Exception.Message)")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'MkdirCreateFailed', 'WriteError', $p)
                $PSCmdlet.ThrowTerminatingError($err)
            }
        }
    }
}