function head {
    <#
    .SYNOPSIS
        Linux-style head for PowerShell.
    .DESCRIPTION
        Wraps Get-Content with GNU head flag names. Outputs the first N lines
        or bytes of files or piped content. Supports multiple files with
        filename headers matching GNU head behavior.
    .EXAMPLE
        head -n 20 logfile.txt
    .EXAMPLE
        Get-ChildItem *.log | head -n 5
    .EXAMPLE
        "line1", "line2", "line3" | head -n 2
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
        [switch]$VerboseHeaders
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
        # Merge explicit Path parameter with pipeline paths
        $allPaths = [System.Collections.Generic.List[string]]::new()
        if ($Path) { foreach ($p in $Path) { $allPaths.Add($p) } }
        foreach ($p in $script:pipelinePaths) { $allPaths.Add($p) }

        # Handle pipeline string input (no file paths)
        if ($script:pipelineStrings.Count -gt 0 -and $allPaths.Count -eq 0) {
            if ($Bytes -gt 0) {
                $joined = $script:pipelineStrings -join "`n"
                if ($joined.Length -gt $Bytes) {
                    $joined = $joined.Substring(0, $Bytes)
                }
                Write-Output $joined
            } else {
                $count = 0
                foreach ($line in $script:pipelineStrings) {
                    if ($count -ge $Lines) { break }
                    Write-Output $line
                    $count++
                }
            }
            return
        }

        # No input at all
        if ($allPaths.Count -eq 0) {
            return
        }

        $showHeaders = ($allPaths.Count -gt 1 -or $VerboseHeaders) -and -not $Quiet

        foreach ($filePath in $allPaths) {
            if (-not (Test-Path -LiteralPath $filePath)) {
                Write-Error "head: cannot open '$filePath' for reading: No such file or directory"
                continue
            }

            if ($showHeaders) {
                Write-Output "==> $filePath <=="
            }

            if ($Bytes -gt 0) {
                # Read as bytes then convert to string, truncated at $Bytes
                $rawBytes = [System.IO.File]::ReadAllBytes($filePath)
                $take = [Math]::Min($rawBytes.Length, $Bytes)
                if ($take -gt 0) {
                    $text = [System.Text.Encoding]::UTF8.GetString($rawBytes, 0, $take)
                    Write-Output $text
                }
            } else {
                # Use -TotalCount for performance (avoids reading entire file)
                $content = Get-Content -LiteralPath $filePath -TotalCount $Lines -ErrorAction SilentlyContinue
                if ($null -ne $content) {
                    foreach ($line in $content) {
                        Write-Output $line
                    }
                }
            }
        }
    }
}