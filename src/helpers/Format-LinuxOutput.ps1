function Get-LinuxFsValue {
    <#
    .SYNOPSIS
        Reads a filesystem property that may only exist on some platforms
        (UnixFileMode, Uid, Gid, LinkCount), via ETS first, then reflection.
    #>
    param(
        [object]$Item,
        [string]$PropertyName
    )

    $prop = $Item.PSObject.Properties[$PropertyName]
    if ($prop) { return $prop.Value }
    try {
        $pi = $Item.GetType().GetProperty($PropertyName)
        if (-not $pi) {
            $pi = $Item.GetType().GetProperty($PropertyName, [System.Reflection.BindingFlags]'Instance,NonPublic,Public')
        }
        if ($pi) { return $pi.GetValue($Item) }
    } catch { }
    return $null
}

function Get-LinuxUserName {
    <#
    .SYNOPSIS
        Resolves a Unix uid to a user name, cached from /etc/passwd.
        Falls back to the numeric uid, like GNU ls does for unknown ids.
    #>
    param([int]$Uid)

    if (-not $script:LinuxUserCache) {
        $script:LinuxUserCache = @{}
        foreach ($line in (Get-Content /etc/passwd -ErrorAction SilentlyContinue)) {
            $f = $line -split ':'
            if ($f.Count -ge 3) { $script:LinuxUserCache[[int]$f[2]] = $f[0] }
        }
    }
    if ($script:LinuxUserCache.ContainsKey($Uid)) { return $script:LinuxUserCache[$Uid] }
    return "$Uid"
}

function Get-LinuxGroupName {
    <#
    .SYNOPSIS
        Resolves a Unix gid to a group name, cached from /etc/group.
    #>
    param([int]$Gid)

    if (-not $script:LinuxGroupCache) {
        $script:LinuxGroupCache = @{}
        foreach ($line in (Get-Content /etc/group -ErrorAction SilentlyContinue)) {
            $f = $line -split ':'
            if ($f.Count -ge 3) { $script:LinuxGroupCache[[int]$f[2]] = $f[0] }
        }
    }
    if ($script:LinuxGroupCache.ContainsKey($Gid)) { return $script:LinuxGroupCache[$Gid] }
    return "$Gid"
}

function Format-LinuxOutput {
    <#
    .SYNOPSIS
        Shared formatting helper for Linux-style command output.
    .DESCRIPTION
        Converts PowerShell objects to Linux-like text representation when needed.
        Used by commands that must print text rather than pass objects downstream.
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [ValidateSet('ls-long', 'ls-short', 'grep')]
        [string]$Format = 'ls-short'
    )

    process {
        switch ($Format) {
            'ls-long' {
                # Mimic `ls -l` output: permissions links owner group size date name
                $item = $InputObject
                $isDir = $item.PSIsContainer
                $mode = if ($isDir) { 'd' } else { '-' }

                # Permissions: real POSIX bits where the platform provides them
                # (.NET 7+ / pwsh 7.3+ on Unix, standard octal layout);
                # attribute-derived on Windows or older runtimes.
                $rawMode = Get-LinuxFsValue -Item $item -PropertyName 'UnixFileMode'
                if ($null -ne $rawMode) {
                    $m = [int]$rawMode
                    $perm = ''
                    $perm = $perm + $(if ($m -band 256) { 'r' } else { '-' })
                    $perm = $perm + $(if ($m -band 128) { 'w' } else { '-' })
                    $perm = $perm + $(if ($m -band 64)  { 'x' } else { '-' })
                    $perm = $perm + $(if ($m -band 32)  { 'r' } else { '-' })
                    $perm = $perm + $(if ($m -band 16)  { 'w' } else { '-' })
                    $perm = $perm + $(if ($m -band 8)   { 'x' } else { '-' })
                    $perm = $perm + $(if ($m -band 4)   { 'r' } else { '-' })
                    $perm = $perm + $(if ($m -band 2)   { 'w' } else { '-' })
                    $perm = $perm + $(if ($m -band 1)   { 'x' } else { '-' })
                } else {
                    $writable = -not ($item.Attributes -band [System.IO.FileAttributes]::ReadOnly)
                    $t = if ($writable) { 'rw-' } else { 'r--' }
                    if ($isDir) { $t = $t.Substring(0, 2) + 'x' }
                    $perm = $t + $t + $t
                }
                $mode += $perm

                # Link count when the runtime exposes it; 1 otherwise
                $links = Get-LinuxFsValue -Item $item -PropertyName 'LinkCount'
                if ($null -eq $links -or $links -lt 1) { $links = 1 }

                # Owner / group: real ids on Unix (mapped through /etc/passwd and
                # /etc/group), ACL owner on Windows, current user as last resort.
                $uid = Get-LinuxFsValue -Item $item -PropertyName 'Uid'
                if ($null -ne $uid) {
                    $owner = Get-LinuxUserName -Uid ([int]$uid)
                    $gid = Get-LinuxFsValue -Item $item -PropertyName 'Gid'
                    $group = if ($null -ne $gid) { Get-LinuxGroupName -Gid ([int]$gid) } else { $owner }
                } else {
                    try { $owner = (Get-Acl -LiteralPath $item.FullName -ErrorAction Stop).Owner } catch { $owner = '' }
                    if ($owner -match '\\(.+)$') { $owner = $Matches[1] }
                    if (-not $owner) {
                        $owner = if ($env:USERNAME) { $env:USERNAME } else { $env:USER }
                    }
                    if (-not $owner) { $owner = 'unknown' }
                    $group = $owner
                }

                $size = if ($isDir) { 4096 } else { $item.Length }
                $date = $item.LastWriteTime.ToString('MMM dd HH:mm')
                '{0} {1,3} {2,-8} {3,-8} {4,8} {5} {6}' -f $mode, $links, $owner, $group, $size, $date, $item.Name
            }
            'ls-short' {
                $InputObject.Name
            }
            'grep' {
                # filename:linenumber:line format
                '{0}:{1}:{2}' -f $InputObject.Filename, $InputObject.LineNumber, $InputObject.Line
            }
        }
    }
}
