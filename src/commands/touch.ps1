function touch {
    <#
    .SYNOPSIS
        Linux-style touch for PowerShell.
    .DESCRIPTION
        Wraps New-Item and Set-ItemProperty with GNU touch flag names.
        Creates empty files or updates timestamps. No output by default;
        returns FileInfo objects silently for pipeline compatibility.
    .EXAMPLE
        touch newfile.txt
    .EXAMPLE
        touch -d "2024-01-15 10:30:00" existing.txt
    .EXAMPLE
        touch -r reference.txt target.txt
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [string[]]$Path,

        [Alias('a')]
        [switch]$AccessTime,

        [Alias('m')]
        [switch]$ModifyTime,

        [Alias('c')]
        [switch]$NoCreate,

        [Alias('d')]
        [string]$Date,

        [Alias('r')]
        [string]$Reference
    )

    begin {
        # Determine target timestamp
        if ($Reference) {
            $refItem = Get-Item -Path $Reference -ErrorAction SilentlyContinue
            if (-not $refItem) {
                $ex = [System.IO.FileNotFoundException]::new("touch: cannot stat '$Reference': No such file or directory")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TouchReferenceNotFound', 'ObjectNotFound', $Reference)
                $PSCmdlet.ThrowTerminatingError($err)
            }
            if ($AccessTime) {
                $targetTime = $refItem.LastAccessTime
            } else {
                $targetTime = $refItem.LastWriteTime
            }
        } elseif ($Date) {
            try {
                $targetTime = [datetime]::Parse($Date)
            } catch {
                Write-Error "touch: invalid date format '$Date'"
                return
            }
        } else {
            $targetTime = Get-Date
        }
    }

    process {
        foreach ($p in $Path) {
            $resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($p)
            $exists = Test-Path -LiteralPath $resolvedPath

            if (-not $exists) {
                if ($NoCreate) {
                    continue
                }

                # Parent directory must exist
                $parentDir = Split-Path -Path $resolvedPath -Parent
                if (-not (Test-Path -LiteralPath $parentDir)) {
                    $ex = [System.IO.DirectoryNotFoundException]::new("touch: cannot touch '$p': No such file or directory")
                    $err = [System.Management.Automation.ErrorRecord]::new($ex, 'TouchParentNotFound', 'ObjectNotFound', $p)
                    $PSCmdlet.ThrowTerminatingError($err)
                }

                try {
                    $item = New-Item -Path $resolvedPath -ItemType File -Force -ErrorAction Stop
                    $item.LastWriteTime = $targetTime
                    if ($AccessTime) {
                        try { $item.LastAccessTime = $targetTime } catch { }
                    }
                } catch {
                    Write-Error "touch: cannot touch '$p': $($_.Exception.Message)"
                    continue
                }
            } else {
                $item = Get-Item -LiteralPath $resolvedPath

                if ($AccessTime -and -not $ModifyTime) {
                    # Access time only (fallback to LastWriteTime on unsupported platforms)
                    try {
                        $item.LastAccessTime = $targetTime
                    } catch {
                        $item.LastWriteTime = $targetTime
                    }
                } elseif ($ModifyTime -and -not $AccessTime) {
                    # Modify time only
                    $item.LastWriteTime = $targetTime
                } else {
                    # Default: update both (or just LastWriteTime as primary)
                    $item.LastWriteTime = $targetTime
                    if ($AccessTime) {
                        try { $item.LastAccessTime = $targetTime } catch { }
                    }
                }
            }
        }
    }
}