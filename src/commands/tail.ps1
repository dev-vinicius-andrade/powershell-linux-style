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

        The -f/--Follow flag polls the file for growth every 250ms and
        prints new lines as they are appended. If the file shrinks
        (truncation/rotation), the position resets to the start of the
        file. Follow mode supports exactly one file. A missing file at
        start is an error (GNU tail retries; this version does not).

        -FollowSeconds is a safety/test hook: when greater than 0, the
        follow loop exits after that many seconds instead of following
        until interrupted (Ctrl+C).
    .EXAMPLE
        tail -n 20 logfile.txt
    .EXAMPLE
        Get-Content log.txt | tail -n 5
    .EXAMPLE
        tail -c 100 largefile.bin
    .EXAMPLE
        tail -v file1.txt file2.txt
    .EXAMPLE
        tail -f -n 5 logfile.txt   # follow until Ctrl+C
    .EXAMPLE
        tail -f -FollowSeconds 2 logfile.txt   # follow for 2 seconds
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
        [switch]$Follow,

        [double]$FollowSeconds = 0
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

        # GNU-style follow mode: print last N lines, then poll for growth.
        if ($Follow) {
            if ($allPaths.Count -gt 1) {
                Write-Error "tail: -f supports exactly one file"
                return
            }
            $followPath = $allPaths[0]
            if (-not (Test-Path -LiteralPath $followPath)) {
                Write-Error "tail: cannot open '$followPath': No such file or directory"
                return
            }

            $allLines = @(Get-Content -LiteralPath $followPath -ErrorAction SilentlyContinue)
            if ($Lines -gt 0 -and $allLines.Count -gt 0) {
                $count = [Math]::Min($Lines, $allLines.Count)
                for ($i = $allLines.Count - $count; $i -lt $allLines.Count; $i++) {
                    Write-Output $allLines[$i]
                }
            }
            $shownLines = $allLines.Count
            $lastSize = (Get-Item -LiteralPath $followPath).Length

            # GNU truncation rule: if the file size shrinks, reset to the start.
            # Growth is detected by size; new lines are printed by line count.
            # Ctrl+C (SIGINT) interrupts Start-Sleep and terminates the loop naturally.
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            while ($true) {
                Start-Sleep -Milliseconds 250
                $fileInfo = Get-Item -LiteralPath $followPath -ErrorAction SilentlyContinue
                if ($null -eq $fileInfo) {
                    # File vanished (e.g. rotated away): keep waiting for it to return.
                    continue
                }
                if ($fileInfo.Length -lt $lastSize) {
                    # Truncated or rotated: reset to the start of the file.
                    $current = @(Get-Content -LiteralPath $followPath -ErrorAction SilentlyContinue)
                    foreach ($line in $current) { Write-Output $line }
                    $shownLines = $current.Count
                    $lastSize = $fileInfo.Length
                } elseif ($fileInfo.Length -gt $lastSize) {
                    $current = @(Get-Content -LiteralPath $followPath -ErrorAction SilentlyContinue)
                    for ($i = $shownLines; $i -lt $current.Count; $i++) {
                        Write-Output $current[$i]
                    }
                    $shownLines = $current.Count
                    $lastSize = $fileInfo.Length
                }
                if ($FollowSeconds -gt 0 -and $sw.Elapsed.TotalSeconds -ge $FollowSeconds) { break }
            }
            return
        }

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
