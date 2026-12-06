function tail {
    <#
    .SYNOPSIS
        Linux-style tail for PowerShell.
    .DESCRIPTION
        Wraps Get-Content + Select-Object -Last with GNU tail flag names.
        Accepts pipeline input (strings or file paths) and outputs string
        objects by default for pipeline compatibility.

        NOTE: Unlike GNU tail, this implementation must read the entire
        content before selecting the last N lines because Get-Content has
        no -TotalCount equivalent for tail. Large files will be fully read
        into memory.

        The -f/--Follow flag is not implemented in v1; it emits a warning
        and returns the static last-N-lines result.
    .EXAMPLE
        tail -n 20 logfile.txt
    .EXAMPLE
        Get-Content log.txt | tail -n 5
    .EXAMPLE
        tail -c 100 largefile.bin
    .EXAMPLE
        tail -v file1.txt file2.txt
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('n')]
        [int]$Lines = 10,

        [Alias('c')]
        [int]$Bytes = 0,

        [Alias('q')]
        [switch]$Quiet,

        [Alias('v')]
        [switch]$VerboseHeaders,

        [Alias('f')]
        [switch]$Follow
    )

    begin {
        $script:pipelinePaths = [System.Collections.Generic.List[string]]::new()
        $script:pipelineStrings = [System.Collections.Generic.List[string]]::new()
    }

    process {
        if ($null -ne $InputObject) {
            if ($InputObject -is [System.IO.FileInfo] -or $InputObject -is [System.IO.DirectoryInfo]) {
                $script:pipelinePaths.Add($InputObject.FullName)
            } else {
                $script:pipelineStrings.Add([string]$InputObject)
            }
        }
    }

    end {
        # Emit follow warning if requested
        if ($Follow) {
            Write-Warning "tail: follow mode (-f) is not supported in this version."
        }

        # Merge explicit Path parameter with pipeline paths
        $allPaths = [System.Collections.Generic.List[string]]::new()
        if ($Path) { foreach ($p in $Path) { $allPaths.Add($p) } }
        foreach ($p in $script:pipelinePaths) { $allPaths.Add($p) }

        # Handle pipeline string input (no file paths)
        if ($script:pipelineStrings.Count -gt 0 -and $allPaths.Count -eq 0) {
            $joined = $script:pipelineStrings -join "`n"
            if ($Bytes -gt 0) {
                $len = $joined.Length
                $start = [Math]::Max(0, $len - $Bytes)
                Write-Output $joined.Substring($start)
            } else {
                $linesArray = $script:pipelineStrings.ToArray()
                $count = [Math]::Min($Lines, $linesArray.Count)
                $startIndex = $linesArray.Count - $count
                for ($i = $startIndex; $i -lt $linesArray.Count; $i++) {
                    Write-Output $linesArray[$i]
                }
            }
            return
        }

        # No paths and no pipeline strings — nothing to do
        if ($allPaths.Count -eq 0) { return }

        $showHeaders = ($allPaths.Count -gt 1 -and -not $Quiet) -or $VerboseHeaders

        foreach ($filePath in $allPaths) {
            if (-not (Test-Path -LiteralPath $filePath)) {
                Write-Error "tail: cannot open '$filePath': No such file or directory"
                continue
            }

            if ($showHeaders -and -not $Quiet) {
                Write-Output "==> $filePath <=="
            }

            if ($Bytes -gt 0) {
                # Approximate bytes via character count
                $content = Get-Content -Path $filePath -Raw -ErrorAction SilentlyContinue
                if ($null -eq $content) { continue }
                $len = $content.Length
                $start = [Math]::Max(0, $len - $Bytes)
                Write-Output $content.Substring($start)
            } else {
                $allLines = @(Get-Content -Path $filePath -ErrorAction SilentlyContinue)
                if ($allLines.Count -eq 0) { continue }
                $count = [Math]::Min($Lines, $allLines.Count)
                $selected = $allLines | Select-Object -Last $count
                foreach ($line in $selected) {
                    Write-Output $line
                }
            }
        }
    }
}