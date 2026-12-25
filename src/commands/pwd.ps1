function pwd {
    <#
    .SYNOPSIS
        Linux-style pwd for PowerShell.
    .DESCRIPTION
        Prints the current working directory as a string.
        By default (-L) prints the logical path, as recorded by the session
        (symlinks are not resolved). With -P prints the physical path,
        resolving all symlinks in the path.
        Takes no positional arguments. Pipeline input is accepted and ignored.
    .EXAMPLE
        pwd
    .EXAMPLE
        pwd -L
    .EXAMPLE
        pwd -P
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        [object[]]$InputObject,

        [Alias('L')]
        [switch]$Logical,

        [Alias('P')]
        [switch]$Physical
    )

    process {
        # Pipeline input is accepted for compatibility and ignored,
        # matching GNU pwd, which takes no input.
    }

    end {
        # -P wins when both -L and -P are given; -L is the default.
        if ($Physical) {
            $path = [System.IO.Path]::GetFullPath($PWD.Path)
            $root = [System.IO.Path]::GetPathRoot($path)

            # Resolve symlinks one ancestor at a time, deepest first,
            # restarting after each replacement so targets that are
            # themselves symlinks (or contain symlinked parents) resolve too.
            while ($true) {
                $found = $false
                $dir = [System.IO.DirectoryInfo]::new($path)
                while ($dir -and $dir.FullName.Length -gt $root.Length) {
                    if ($dir.LinkTarget) {
                        $target = $dir.ResolveLinkTarget($false)
                        if ($target -and $target.FullName) {
                            $remainder = $path.Substring($dir.FullName.Length).TrimStart(
                                [System.IO.Path]::DirectorySeparatorChar,
                                [System.IO.Path]::AltDirectorySeparatorChar)
                            $path = if ($remainder) {
                                [System.IO.Path]::GetFullPath((Join-Path $target.FullName $remainder))
                            } else {
                                $target.FullName
                            }
                            $found = $true
                            break
                        }
                    }
                    $dir = $dir.Parent
                }
                if (-not $found) { break }
            }
            $path
        } else {
            [string]$PWD.Path
        }
    }
}
