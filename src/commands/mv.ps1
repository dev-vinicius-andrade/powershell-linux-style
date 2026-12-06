function mv {
    <#
    .SYNOPSIS
        Linux-style mv for PowerShell.
    .DESCRIPTION
        Wraps Move-Item with GNU mv flag names.
        Moves or renames files and directories. No output by default;
        use -v to print each move operation.
    .EXAMPLE
        mv source.txt destination.txt
    .EXAMPLE
        mv file1.txt file2.txt /target/dir/
    .EXAMPLE
        mv -f source.txt existing.txt
    .EXAMPLE
        mv -v oldname.txt newname.txt
    #>
    [CmdletBinding(DefaultParameterSetName = 'Default', ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [string[]]$Path,

        [Parameter(Mandatory, Position = 1)]
        [string]$Destination,

        [Alias('f')]
        [switch]$Force,

        [Alias('i')]
        [switch]$Interactive,

        [Alias('n')]
        [switch]$NoClobber,

        [Alias('v')]
        [switch]$VerboseOutput
    )

    begin {
        if ($Interactive) {
            $ConfirmPreference = 'Low'
        } else {
            $ConfirmPreference = 'None'
        }
    }

    process {
        # Collect all paths (from parameter and pipeline)
        $allPaths = @()
        foreach ($p in $Path) {
            $allPaths += $p
        }

        # Determine if single or multi-source mode
        $isMultiSource = $allPaths.Count -gt 1

        # For multi-source, destination must be an existing directory
        if ($isMultiSource) {
            $resolvedDest = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
            if (-not (Test-Path -LiteralPath $resolvedDest -PathType Container)) {
                $ex = [System.IO.DirectoryNotFoundException]::new("mv: target '$Destination' is not a directory")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'MvTargetNotDirectory', 'ObjectNotFound', $Destination)
                $PSCmdlet.ThrowTerminatingError($err)
            }
        }

        foreach ($source in $allPaths) {
            $resolvedSource = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($source)

            # Check source exists
            if (-not (Test-Path -LiteralPath $resolvedSource)) {
                $ex = [System.IO.FileNotFoundException]::new("mv: cannot stat '$source': No such file or directory")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'MvSourceNotFound', 'ObjectNotFound', $source)
                $PSCmdlet.WriteError($err)
                continue
            }

            # Determine effective destination
            if ($isMultiSource) {
                $sourceName = Split-Path -Path $resolvedSource -Leaf
                $effectiveDest = Join-Path -Path $Destination -ChildPath $sourceName
            } else {
                $effectiveDest = $Destination
            }

            $resolvedEffectiveDest = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($effectiveDest)
            $destExists = Test-Path -LiteralPath $resolvedEffectiveDest

            # Handle -n (no-clobber): skip if destination exists
            if ($NoClobber -and $destExists) {
                continue
            }

            # Build Move-Item parameters
            $moveParams = @{
                Path        = $resolvedSource
                Destination = $resolvedEffectiveDest
                ErrorAction = 'Stop'
            }

            if ($Force) {
                $moveParams['Force'] = $true
            }

            # For interactive mode, let ConfirmPreference handle prompting
            # Move-Item respects $ConfirmPreference when ConfirmImpact is set

            try {
                Move-Item @moveParams
                if ($VerboseOutput) {
                    Write-Information "'$source' -> '$effectiveDest'" -InformationAction Continue
                }
            } catch {
                $ex = [System.Exception]::new("mv: cannot move '$source' to '$effectiveDest': $($_.Exception.Message)", $_.Exception)
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'MvMoveFailed', 'WriteError', $source)
                $PSCmdlet.WriteError($err)
            }
        }
    }
}