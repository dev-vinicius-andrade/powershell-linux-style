function basename {
    <#
    .SYNOPSIS
        Linux-style basename for PowerShell.
    .DESCRIPTION
        Prints the last component of each path, stripping any trailing
        slashes and leading directory components. Without -a only the
        first path is processed; with -a every path is processed. With
        -s SUFFIX, a trailing SUFFIX is removed from the result (only
        when stripping would leave a non-empty name). Accepts one or
        more positional paths and pipeline input of paths. Output is
        strings, one per processed path.
    .PARAMETER Path
        Path(s) to reduce to their last component.
    .PARAMETER All
        Process all arguments instead of only the first. Alias: -a
    .PARAMETER Suffix
        Suffix to strip from the result. Alias: -s
    .EXAMPLE
        basename /home/user/file.txt
    .EXAMPLE
        basename -a /a/b.txt /c/d.txt
    .EXAMPLE
        basename -s .txt /home/user/file.txt
    .EXAMPLE
        'a/b/c' | basename
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('a')]
        [switch]$All,

        [Alias('s')]
        [string]$Suffix
    )

    begin {
        $pipelinePaths = [System.Collections.Generic.List[string]]::new()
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
            Write-Error 'basename: missing operand'
            return
        }

        $targets = if ($All) { $allPaths } else { @($allPaths[0]) }

        foreach ($target in $targets) {
            if ($null -eq $target -or $target -eq '') {
                '.'
                continue
            }

            # Strip trailing separators; an all-separator path is the root.
            $trimmed = $target.TrimEnd('/', '\')
            if ($trimmed -eq '') {
                '/'
                continue
            }

            $lastSep = $trimmed.LastIndexOfAny([char[]]@('/', '\'))
            $name = if ($lastSep -ge 0) { $trimmed.Substring($lastSep + 1) } else { $trimmed }

            if ($Suffix -and $name.Length -gt $Suffix.Length -and
                $name.EndsWith($Suffix, [System.StringComparison]::Ordinal)) {
                $name = $name.Substring(0, $name.Length - $Suffix.Length)
            }

            $name
        }
    }
}
