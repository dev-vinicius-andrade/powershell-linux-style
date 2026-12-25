function dirname {
    <#
    .SYNOPSIS
        Linux-style dirname for PowerShell.
    .DESCRIPTION
        Prints the directory part of each path: everything before the
        last component, with trailing slashes stripped. A path with no
        directory part yields '.'. Accepts one or more positional paths
        and pipeline input of paths. Output is strings, one per path.
        With -z each result is terminated by a NUL character instead
        of a newline; a warning is emitted because PowerShell returns
        strings, so the NUL is embedded in the string rather than acting
        as a display separator.
    .PARAMETER Path
        Path(s) to reduce to their directory part.
    .PARAMETER ZeroTerminated
        Terminate each result with a NUL character. Alias: -z
    .EXAMPLE
        dirname /home/user/file.txt
    .EXAMPLE
        dirname /home/user /var/log
    .EXAMPLE
        dirname -z /home/user/file.txt
    .EXAMPLE
        'a/b/c' | dirname
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('z')]
        [switch]$ZeroTerminated
    )

    begin {
        $pipelinePaths = [System.Collections.Generic.List[string]]::new()
        if ($ZeroTerminated) {
            Write-Warning 'dirname: -z (null separator) is approximated: results are returned as strings terminated by a NUL character, not newline-separated display output.'
        }
    }

    process {
        if ($null -ne $InputObject) {
            if ($InputObject -is [System.IO.FileInfo] -or $InputObject -is [System.IO.DirectoryInfo]) {
                $pipelinePaths.Add($InputObject.FullName)
            } else {
                $pipelinePaths.Add([string]$InputObject)
            }
        }
    }

    end {
        $allPaths = [System.Collections.Generic.List[string]]::new()
        if ($null -ne $Path) { foreach ($p in $Path) { $allPaths.Add($p) } }
        foreach ($p in $pipelinePaths) { $allPaths.Add($p) }

        if ($allPaths.Count -eq 0) {
            Write-Error 'dirname: missing operand'
            return
        }

        foreach ($target in $allPaths) {
            if ($null -eq $target -or $target -eq '') {
                $result = '.'
            } else {
                $trimmed = $target.TrimEnd('/', '\')
                if ($trimmed -eq '') {
                    # All separators: the path is the root itself.
                    $result = $target
                } else {
                    $lastSep = $trimmed.LastIndexOfAny([char[]]@('/', '\'))
                    if ($lastSep -lt 0) {
                        $result = '.'
                    } else {
                        $prefix = $trimmed.Substring(0, $lastSep).TrimEnd('/', '\')
                        if ($prefix -eq '') {
                            # Leading separator run only, e.g. '/' or '//'.
                            $run = 0
                            while ($run -lt $trimmed.Length -and ($trimmed[$run] -eq '/' -or $trimmed[$run] -eq '\')) { $run++ }
                            $result = $trimmed.Substring(0, $run)
                        } else {
                            $result = $prefix
                        }
                    }
                }
            }

            if ($ZeroTerminated) { $result += "`0" }
            $result
        }
    }
}
