function tree {
    <#
    .SYNOPSIS
        Linux-style tree for PowerShell.
    .DESCRIPTION
        Wraps Get-ChildItem recursively and prints a directory tree using
        box-drawing characters (├──, └──, │). Accepts pipeline input of paths.
        Outputs formatted text (strings), matching GNU tree behavior.
    .PARAMETER Path
        Directory (or file) to display. Defaults to the current directory.
    .PARAMETER All
        Show hidden entries (names starting with '.'). Alias: -a
    .PARAMETER DirectoriesOnly
        Show directories only. Alias: -d
    .PARAMETER MaxDepth
        Maximum display depth. 0 shows only the root, 1 shows only its
        immediate children. Alias: -L
    .PARAMETER Ignore
        Comma-separated wildcard patterns. Matching entries are pruned
        entirely (directories are not descended into). Alias: -I
    .PARAMETER Pattern
        Only print files whose names match this wildcard pattern.
        Directories are always shown as containers and always traversed.
        Alias: -P
    .EXAMPLE
        tree
    .EXAMPLE
        tree -a -L 2 /some/dir
    .EXAMPLE
        tree -I '*.log,node_modules' .
    .EXAMPLE
        tree -P '*.txt' .
    .EXAMPLE
        Get-Item /some/dir | tree
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline)]
        [string[]]$Path = '.',

        [Alias('a')]
        [switch]$All,

        [Alias('d')]
        [switch]$DirectoriesOnly,

        [Alias('L')]
        [int]$MaxDepth = -1,

        [Alias('I')]
        [string]$Ignore,

        [Alias('P')]
        [string]$Pattern
    )

    process {
        foreach ($root in $Path) {
            if (-not (Test-Path -LiteralPath $root)) {
                Write-Error "tree: $root : No such file or directory"
                continue
            }

            $item = Get-Item -LiteralPath $root -ErrorAction SilentlyContinue
            if (-not $item) {
                Write-Error "tree: $root : No such file or directory"
                continue
            }

            $lines = [System.Collections.Generic.List[string]]::new()
            $dirCount = 0
            $fileCount = 0

            if (-not $item.PSIsContainer) {
                # Single file root: GNU tree prints just the name.
                $lines.Add($root)
                $fileCount = 1
            } else {
                $lines.Add($root)

                $ignorePatterns = @()
                if ($Ignore) {
                    $ignorePatterns = @($Ignore -split ',' | Where-Object { $_ -ne '' })
                }

                function Test-Ignored {
                    param([string]$Name, [string[]]$Patterns)
                    foreach ($p in $Patterns) {
                        if ($Name -like $p) { return $true }
                    }
                    return $false
                }

                function Get-TreeChildren {
                    param(
                        [string]$DirPath,
                        [string]$Prefix,
                        [int]$ChildDepth,
                        [bool]$ShowAll,
                        [bool]$DirsOnly,
                        [int]$DepthLimit,
                        [string[]]$IgnorePatterns,
                        [string]$FilePattern
                    )
                    # Returns lines for children of $DirPath at $ChildDepth.
                    # $Prefix is the accumulated indent for this level.
                    $children = @(Get-ChildItem -LiteralPath $DirPath -Force -ErrorAction SilentlyContinue |
                        Where-Object {
                            if (-not $ShowAll -and ($_.Name -like '.*' -or ($_.Attributes -band [System.IO.FileAttributes]::Hidden))) { return $false }
                            if (Test-Ignored -Name $_.Name -Patterns $IgnorePatterns) { return $false }
                            if ($DirsOnly -and -not $_.PSIsContainer) { return $false }
                            return $true
                        } |
                        Sort-Object -Property Name)

                    # Displayed entries: all dirs, plus files matching -P (or all files if no -P).
                    $displayed = @($children | Where-Object {
                        if ($_.PSIsContainer) { return $true }
                        if (-not $FilePattern) { return $true }
                        return ($_.Name -like $FilePattern)
                    })

                    $result = [System.Collections.Generic.List[string]]::new()
                    for ($i = 0; $i -lt $displayed.Count; $i++) {
                        $child = $displayed[$i]
                        $isLast = ($i -eq $displayed.Count - 1)
                        $branch = if ($isLast) { '└── ' } else { '├── ' }
                        $result.Add("$Prefix$branch$($child.Name)")

                        if ($child.PSIsContainer) {
                            $script:treeDirCount++
                            if ($DepthLimit -lt 0 -or $ChildDepth -lt $DepthLimit) {
                                $childPrefix = if ($isLast) { "$Prefix    " } else { "$Prefix│   " }
                                foreach ($sub in (Get-TreeChildren -DirPath $child.FullName -Prefix $childPrefix -ChildDepth ($ChildDepth + 1) -ShowAll $ShowAll -DirsOnly $DirsOnly -DepthLimit $DepthLimit -IgnorePatterns $IgnorePatterns -FilePattern $FilePattern)) {
                                    $result.Add($sub)
                                }
                            }
                        } else {
                            $script:treeFileCount++
                        }
                    }
                    return $result.ToArray()
                }

                $script:treeDirCount = 0
                $script:treeFileCount = 0
                if ($MaxDepth -lt 0 -or $MaxDepth -ge 1) {
                    foreach ($line in (Get-TreeChildren -DirPath $item.FullName -Prefix '' -ChildDepth 1 -ShowAll $All.IsPresent -DirsOnly $DirectoriesOnly.IsPresent -DepthLimit $MaxDepth -IgnorePatterns $ignorePatterns -FilePattern $Pattern)) {
                        $lines.Add($line)
                    }
                }
                $dirCount = $script:treeDirCount
                $fileCount = $script:treeFileCount
            }

            foreach ($line in $lines) { Write-Output $line }
            Write-Output ''
            Write-Output "$dirCount directories, $fileCount files"
        }
    }
}
