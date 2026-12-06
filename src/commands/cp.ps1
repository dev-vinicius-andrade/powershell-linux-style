function cp {
    <#
    .SYNOPSIS
        Linux-style cp for PowerShell.
    .DESCRIPTION
        Wraps Copy-Item with GNU cp flag names.
        Copies files and directories with familiar Linux/Bash syntax.
        Returns silently by default; use -v to print each copy operation.
    .EXAMPLE
        cp source.txt destination.txt
    .EXAMPLE
        cp -r srcdir destdir
    .EXAMPLE
        cp -f -v file1.txt file2.txt /target/dir/
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'None')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [string[]]$Path,

        [Parameter(Mandatory, Position = 1)]
        [string]$Destination,

        [Alias('r')]
        [switch]$Recursive,

        [Alias('f')]
        [switch]$Force,

        [Alias('i')]
        [switch]$Interactive,

        [Alias('v')]
        [switch]$VerboseOutput,

        [Alias('n')]
        [switch]$NoClobber
    )

    begin {
        # Set ConfirmImpact based on -i flag
        if ($Interactive) {
            $ConfirmPreference = 'Low'
        }
    }

    process {
        # Collect all source paths
        $sources = @($Path)

        # Validate that we have at least one source
        if ($sources.Count -eq 0) {
            $ex = [System.ArgumentException]::new("cp: missing source operand")
            $err = [System.Management.Automation.ErrorRecord]::new($ex, 'CpMissingSource', 'InvalidArgument', $null)
            $PSCmdlet.ThrowTerminatingError($err)
        }

        # Check if destination exists and is a directory
        $destExists = Test-Path -LiteralPath $Destination
        $destIsDir = $false
        if ($destExists) {
            $destItem = Get-Item -LiteralPath $Destination -Force
            $destIsDir = $destItem.PSIsContainer
        }

        # Multiple sources require destination to be an existing directory
        if ($sources.Count -gt 1 -and -not $destIsDir) {
            $ex = [System.IO.DirectoryNotFoundException]::new("cp: target '$Destination' is not a directory")
            $err = [System.Management.Automation.ErrorRecord]::new($ex, 'CpTargetNotDirectory', 'ObjectNotFound', $Destination)
            $PSCmdlet.ThrowTerminatingError($err)
        }

        foreach ($source in $sources) {
            # Resolve source path
            $resolvedSource = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($source)

            # Check if source exists
            if (-not (Test-Path -LiteralPath $resolvedSource)) {
                $ex = [System.IO.FileNotFoundException]::new("cp: cannot stat '$source': No such file or directory")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'CpSourceNotFound', 'ObjectNotFound', $source)
                $PSCmdlet.ThrowTerminatingError($err)
            }

            $sourceItem = Get-Item -LiteralPath $resolvedSource -Force

            # Check if source is a directory without -r flag
            if ($sourceItem.PSIsContainer -and -not $Recursive) {
                $ex = [System.IO.IOException]::new("cp: -r not specified; omitting directory '$source'")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'CpOmittingDirectory', 'InvalidOperation', $source)
                $PSCmdlet.ThrowTerminatingError($err)
            }

            # Determine actual destination path
            $actualDest = $Destination
            if ($destIsDir) {
                # When destination is a directory, copy into it with same name
                $actualDest = Join-Path -Path $Destination -ChildPath $sourceItem.Name
            }

            # Handle -n (no clobber) - skip if destination exists
            if ($NoClobber -and (Test-Path -LiteralPath $actualDest)) {
                if ($VerboseOutput) {
                    Write-Host "cp: skipping '$source' -> '$actualDest' (exists)"
                }
                continue
            }

            # Build Copy-Item parameters
            $copyParams = @{
                Path = $resolvedSource
                Destination = $actualDest
                ErrorAction = 'Stop'
            }

            if ($Recursive) {
                $copyParams.Recurse = $true
            }

            if ($Force) {
                $copyParams.Force = $true
            }

            if ($Interactive) {
                $copyParams.Confirm = $true
            }

            # Perform the copy
            try {
                Copy-Item @copyParams

                if ($VerboseOutput) {
                    Write-Output "'$source' -> '$actualDest'"
                }
            } catch {
                $ex = [System.IO.IOException]::new("cp: cannot copy '$source' to '$actualDest': $($_.Exception.Message)")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'CpCopyFailed', 'WriteError', $source)
                $PSCmdlet.WriteError($err)
            }
        }
    }
}