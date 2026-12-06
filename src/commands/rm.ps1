function rm {
    <#
    .SYNOPSIS
        Linux-style rm for PowerShell.
    .DESCRIPTION
        Wraps Remove-Item with GNU rm flag names.
        Removes files and directories. No output by default;
        use -v to print each removed path.
    .EXAMPLE
        rm file.txt
    .EXAMPLE
        rm -r directory/
    .EXAMPLE
        rm -f missing.txt
    .EXAMPLE
        rm -rv olddir/
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Alias('r')]
        [switch]$Recursive,

        [Alias('f')]
        [switch]$Force,

        [Alias('i')]
        [switch]$Interactive,

        [Alias('v')]
        [switch]$VerboseOutput
    )

    process {
        foreach ($p in $Path) {
            $resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($p)
            $exists = Test-Path -LiteralPath $resolvedPath

            if (-not $exists) {
                if (-not $Force) {
                    $ex = [System.IO.FileNotFoundException]::new("rm: cannot remove '$p': No such file or directory")
                    $err = [System.Management.Automation.ErrorRecord]::new($ex, 'RmFileNotFound', 'ObjectNotFound', $p)
                    $PSCmdlet.ThrowTerminatingError($err)
                }
                continue
            }

            $item = Get-Item -LiteralPath $resolvedPath -Force

            if ($item.PSIsContainer -and -not $Recursive) {
                $ex = [System.InvalidOperationException]::new("rm: cannot remove '$p': Is a directory")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'RmIsDirectory', 'InvalidOperation', $p)
                $PSCmdlet.ThrowTerminatingError($err)
            }

            if ($Interactive) {
                $itemType = if ($item.PSIsContainer) { 'directory' } else { 'file' }
                $prompt = "rm: remove $itemType '$p'?"
                $response = Read-Host -Prompt $prompt
                if ($response -notin @('y', 'Y', 'yes', 'Yes')) {
                    continue
                }
            }

            try {
                if ($item.PSIsContainer) {
                    Remove-Item -LiteralPath $resolvedPath -Recurse -Force:$Force -ErrorAction Stop
                } else {
                    Remove-Item -LiteralPath $resolvedPath -Force:$Force -ErrorAction Stop
                }

                if ($VerboseOutput) {
                    Write-Output "removed '$p'"
                }
            } catch {
                if (-not $Force) {
                    Write-Error "rm: cannot remove '$p': $($_.Exception.Message)"
                }
            }
        }
    }
}