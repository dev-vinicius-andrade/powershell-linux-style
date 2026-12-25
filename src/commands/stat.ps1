function stat {
    <#
    .SYNOPSIS
        Linux-style stat for PowerShell.
    .DESCRIPTION
        Wraps Get-Item and reports file status in the GNU stat shape.
        Accepts one or more positional paths and pipeline input of paths.

        By default outputs formatted text (strings), one block per path,
        matching GNU stat. With -c, outputs the printf-style format
        string once per path. With -t, outputs a single terse line per
        path: size, blocks, inode, device, links, uid, gid, atime, mtime,
        ctime (epochs for the times). With -f, reports file system status
        via Get-PSDrive instead of file status.

        On Linux, inode, uid, gid, link count, block count, block size,
        device id and access/modify/status-change times come from the
        item's UnixStat property. On other platforms those fall back to
        FileInfo times and 0/1 estimates. -L follows symbolic links and
        reports the target's status.

        Format directives supported by -c: %n (name), %s (size), %F (file
        type), %X/%Y/%Z (access/modify/change epoch seconds), %a
        (permission bits in octal), %A (permission bits and file type in
        human readable form), %U (user numeric id), %G (group name),
        %i (inode), %h (hard link count), plus %u (user name), %g (group
        numeric id), %b (blocks), %B (block size), %x/%y/%z (human
        readable times) and %% (literal %). Unknown directives are left
        as-is. For -f, %n, %i, %l, %t, %T, %s, %S, %b, %f, %a, %c, %d
        are supported with file system meanings.
    .PARAMETER Path
        One or more paths to report on.
    .PARAMETER Format
        printf-style format string. Alias: -c
    .PARAMETER Dereference
        Follow symbolic links. Alias: -L
    .PARAMETER Terse
        Print terse, space-separated status. Alias: -t
    .PARAMETER FileSystem
        Display file system status instead of file status. Alias: -f
    .EXAMPLE
        stat /etc/hosts
    .EXAMPLE
        stat -c '%n %s %F' /etc/hosts
    .EXAMPLE
        stat -t /etc/hosts
    .EXAMPLE
        stat -f /
    .EXAMPLE
        'a.txt', 'b.txt' | stat
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline)]
        [string[]]$Path,

        [Alias('c')]
        [string]$Format,

        [Alias('L')]
        [switch]$Dereference,

        [Alias('t')]
        [switch]$Terse,

        [Alias('f')]
        [switch]$FileSystem,

        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Rest
    )

    begin {
        $firstProcess = $true

        function ConvertTo-Octal {
            param([int]$Value)
            if ($Value -eq 0) { return '0' }
            $digits = ''
            $v = $Value
            while ($v -gt 0) {
                $digits = ([char](48 + ($v % 8))) + $digits
                $v = [int][math]::Floor($v / 8)
            }
            return $digits
        }

        function Get-StatFileSystemType {
            param([string]$Root)
            if ($IsLinux -and (Test-Path -LiteralPath '/proc/self/mountinfo')) {
                foreach ($line in Get-Content -LiteralPath '/proc/self/mountinfo') {
                    $parts = $line -split '\s+'
                    if ($parts.Count -ge 5 -and $parts[4] -eq $Root) {
                        $afterDash = $line.Substring($line.IndexOf(' - ') + 3)
                        return ($afterDash -split '\s+')[0]
                    }
                }
            }
            return 'unknown'
        }

        function Get-StatDrive {
            param([string]$Path)
            $drives = @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)
            $match = $null
            foreach ($drive in $drives) {
                $root = $drive.Root
                if (-not $root) { continue }
                $isMatch = $false
                if ($Path -eq $drive.Name -or $Path -eq "$($drive.Name):" -or $Path -eq "$($drive.Name)\" -or $Path -eq "$($drive.Name):\") {
                    $isMatch = $true
                } elseif ($Path -eq $root -or $Path.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $isMatch = $true
                }
                if ($isMatch -and (-not $match -or $root.Length -gt $match.Root.Length)) {
                    $match = $drive
                }
            }
            return $match
        }

        function Format-StatTime {
            param([datetime]$Time)
            if ($Time -eq [datetime]::MinValue -or $Time.Year -lt 1970) { return '-' }
            $local = $Time.ToLocalTime()
            return $local.ToString('yyyy-MM-dd HH:mm:ss.fff') + ' ' + $local.ToString('zzz')
        }

        function Expand-StatFormat {
            param(
                [string]$Format,
                [System.Collections.IDictionary]$Values
            )
            $out = [System.Text.StringBuilder]::new()
            $i = 0
            while ($i -lt $Format.Length) {
                $ch = $Format[$i]
                if ($ch -ne '%' -or $i + 1 -ge $Format.Length) {
                    [void]$out.Append($ch)
                    $i++
                    continue
                }
                $j = $i + 1
                $flags = ''
                while ($j -lt $Format.Length -and $Format[$j] -match '[0#]') { $flags += $Format[$j]; $j++ }
                $width = ''
                while ($j -lt $Format.Length -and $Format[$j] -match '[0-9]') { $width += $Format[$j]; $j++ }
                if ($j -ge $Format.Length) {
                    [void]$out.Append('%')
                    $i++
                    continue
                }
                $key = $Format[$j]
                if ($key -eq '%') {
                    [void]$out.Append('%')
                } elseif ($Values.ContainsKey([string]$key)) {
                    $value = $Values[$key]
                    if ($key -ceq 'a') {
                        $octal = ConvertTo-Octal -Value ([int]$value)
                        if ($flags -match '#') { $octal = "0$octal" }
                        if ($width -and $flags -match '0') {
                            $octal = $octal.PadLeft([int]$width, '0')
                        } elseif ($width) {
                            $octal = $octal.PadLeft([int]$width, ' ')
                        }
                        [void]$out.Append($octal)
                    } else {
                        [void]$out.Append([string]$value)
                    }
                } else {
                    [void]$out.Append('%')
                    [void]$out.Append($flags)
                    [void]$out.Append($width)
                    [void]$out.Append($key)
                }
                $i = $j + 1
            }
            return $out.ToString()
        }

        function Get-StatFileSystemStatus {
            param([string]$Path)

            $drive = Get-StatDrive -Path $Path
            if (-not $drive) {
                Write-Error "stat: cannot statx '$Path': No such file or directory"
                return
            }

            $used = [long]($drive.Used ?? 0)
            $free = [long]($drive.Free ?? 0)
            $total = $used + $free
            $blockSize = 4096L
            $totalBlocks = if ($total -gt 0) { [long][math]::Floor($total / $blockSize) } else { 0 }
            $freeBlocks = if ($free -gt 0) { [long][math]::Floor($free / $blockSize) } else { 0 }
            $type = Get-StatFileSystemType -Root $drive.Root

            $values = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
            $values['n'] = $Path
            $values['i'] = '0'
            $values['l'] = 255
            $values['t'] = '0'
            $values['T'] = $type
            $values['s'] = $blockSize
            $values['S'] = $blockSize
            $values['b'] = $totalBlocks
            $values['f'] = $freeBlocks
            $values['a'] = $freeBlocks
            $values['c'] = 0
            $values['d'] = 0

            if ($Format) {
                Write-Output (Expand-StatFormat -Format $Format -Values $values)
                return
            }

            if ($Terse) {
                Write-Output "$Path 0 255 0 $blockSize $blockSize $totalBlocks $freeBlocks $freeBlocks 0 0"
                return
            }

            Write-Output " File: `"$Path`""
            Write-Output " ID: $($drive.Name) Namelen: 255     Type: $type"
            Write-Output "Block size: $blockSize       Fundamental block size: $blockSize"
            Write-Output "Blocks: Total: $totalBlocks   Free: $freeBlocks   Available: $freeBlocks"
            Write-Output 'Inodes: Total: 0          Free: 0'
        }

        function Get-StatFileStatus {
            param([string]$Path, [bool]$Dereference)

            $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
            if (-not $item) {
                Write-Error "stat: cannot statx '$Path': No such file or directory"
                return
            }

            $guard = 0
            while ($Dereference -and $item.LinkType -eq 'SymbolicLink' -and $guard -lt 40) {
                $guard++
                $target = $item.ResolvedTarget
                if (-not $target) { $target = $item.LinkTarget }
                if (-not $target) { break }
                $next = Get-Item -LiteralPath $target -ErrorAction SilentlyContinue
                if (-not $next) { break }
                $item = $next
            }

            $us = $item.UnixStat

            $size = if ($us) { [long]$us.Size } elseif ($item.PSIsContainer) { 0 } else { [long]$item.Length }
            $inode = if ($us) { [long]$us.Inode } else { 0 }
            $uid = if ($us) { [long]$us.UserId } else { 0 }
            $gid = if ($us) { [long]$us.GroupId } else { 0 }
            $links = if ($us) { [long]$us.HardlinkCount } else { 1 }
            $blocks = if ($us) { [long]$us.NumberOfBlocks } else { if ($size -gt 0) { [long][math]::Ceiling($size / 512) } else { 0 } }
            $blockSize = if ($us) { [long]$us.BlockSize } else { 4096 }
            $device = if ($us) { [long]$us.DeviceId } else { 0 }

            $accessTime = if ($us) { $us.AccessTime } else { $item.LastAccessTime }
            $modifyTime = if ($us) { $us.ModifiedTime } else { $item.LastWriteTime }
            $changeTime = if ($us) { $us.StatusChangeTime } else { $item.LastWriteTime }
            $birthTime = $item.CreationTime

            $userName = if ($item.User) { [string]$item.User } else { '' }
            $groupName = if ($item.Group) { [string]$item.Group } else { '' }

            $modeOctal = 0
            if ($us) {
                $modeOctal = [int]($us.Mode -band 0x1FF)
            } elseif ($item.UnixMode) {
                $chars = $item.UnixMode.Substring(1).ToCharArray()
                $bits = @('r', 'w', 'x', 'r', 'w', 'x', 'r', 'w', 'x')
                for ($i = 0; $i -lt 9 -and $i -lt $chars.Count; $i++) {
                    if ($chars[$i] -eq $bits[$i]) { $modeOctal = $modeOctal -bor (1 -shl (8 - $i)) }
                }
            }

            $fileType = 'regular file'
            if ($us -and $us.ItemType) {
                switch -CaseSensitive ($us.ItemType) {
                    'File' { $fileType = 'regular file' }
                    'Directory' { $fileType = 'directory' }
                    'SymbolicLink' { $fileType = 'symbolic link' }
                    default { $fileType = $us.ItemType.ToString().ToLowerInvariant() }
                }
            } elseif ($item.LinkType -eq 'SymbolicLink') {
                $fileType = 'symbolic link'
            } elseif ($item.PSIsContainer) {
                $fileType = 'directory'
            }

            $humanMode = if ($item.UnixMode) { [string]$item.UnixMode } else { '' }
            if (-not $humanMode) {
                $humanMode = if ($item.PSIsContainer) { 'd' } else { '-' }
                $humanMode += if ($modeOctal -band 0x100) { 'r' } else { '-' }
                $humanMode += if ($modeOctal -band 0x080) { 'w' } else { '-' }
                $humanMode += if ($modeOctal -band 0x040) { 'x' } else { '-' }
                $humanMode += if ($modeOctal -band 0x020) { 'r' } else { '-' }
                $humanMode += if ($modeOctal -band 0x010) { 'w' } else { '-' }
                $humanMode += if ($modeOctal -band 0x008) { 'x' } else { '-' }
                $humanMode += if ($modeOctal -band 0x004) { 'r' } else { '-' }
                $humanMode += if ($modeOctal -band 0x002) { 'w' } else { '-' }
                $humanMode += if ($modeOctal -band 0x001) { 'x' } else { '-' }
            }

            $values = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
            $values['n'] = $Path
            $values['s'] = $size
            $values['F'] = $fileType
            $values['X'] = [DateTimeOffset]::new($accessTime).ToUnixTimeSeconds()
            $values['Y'] = [DateTimeOffset]::new($modifyTime).ToUnixTimeSeconds()
            $values['Z'] = [DateTimeOffset]::new($changeTime).ToUnixTimeSeconds()
            $values['a'] = $modeOctal
            $values['A'] = $humanMode
            $values['U'] = $uid
            $values['G'] = $groupName
            $values['u'] = $userName
            $values['g'] = $gid
            $values['i'] = $inode
            $values['h'] = $links
            $values['b'] = $blocks
            $values['B'] = $blockSize
            $values['x'] = (Format-StatTime -Time $accessTime)
            $values['y'] = (Format-StatTime -Time $modifyTime)
            $values['z'] = (Format-StatTime -Time $changeTime)

            if ($Format) {
                Write-Output (Expand-StatFormat -Format $Format -Values $values)
                return
            }

            if ($Terse) {
                Write-Output "$size $blocks $inode $('{0:x}' -f $device) $links $uid $gid $($values.X) $($values.Y) $($values.Z)"
                return
            }

            Write-Output " File: `"$Path`""
            Write-Output " Size: $size Blocks: $blocks IO Block: $blockSize device: $('{0:x}' -f $device)h/$($device)d Inode: $inode Links: $links"
            $uidPart = if ($userName) { "$uid/$userName" } else { "$uid" }
            $gidPart = if ($groupName) { "$gid/$groupName" } else { "$gid" }
            Write-Output "Access: ($(ConvertTo-Octal -Value $modeOctal)/$humanMode) Uid: ($uidPart) Gid: ($gidPart)"
            Write-Output "Access: $(Format-StatTime -Time $accessTime)"
            Write-Output "Modify: $(Format-StatTime -Time $modifyTime)"
            Write-Output "Change: $(Format-StatTime -Time $changeTime)"
            if ($birthTime -and $birthTime.Year -ge 1970) {
                Write-Output "Birth: $(Format-StatTime -Time $birthTime)"
            } else {
                Write-Output 'Birth: -'
            }
        }
    }

    process {
        if ($firstProcess -and $Rest -and $Rest.Count -gt 0) {
            $Path = @($Path) + @($Rest)
        }
        $firstProcess = $false

        if (-not $Path -or $Path.Count -eq 0) {
            if ($FileSystem) {
                $Path = @((Get-Location).Path)
            } else {
                Write-Error 'stat: missing operand'
                return
            }
        }

        foreach ($p in $Path) {
            if ($FileSystem) {
                Get-StatFileSystemStatus -Path $p
            } else {
                Get-StatFileStatus -Path $p -Dereference:$Dereference.IsPresent
            }
        }
    }
}
