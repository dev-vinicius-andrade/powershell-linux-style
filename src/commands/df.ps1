function df {
    <#
    .SYNOPSIS
        Linux-style df for PowerShell.
    .DESCRIPTION
        Wraps Get-PSDrive and reports filesystem usage in the GNU df shape:
        Filesystem, Size, Used, Avail, UsePercent, MountedOn.

        Output is always objects (PSCustomObject), never pre-formatted text,
        so results can be piped to other commands. By default Size, Used and
        Avail are raw byte counts ([long]); with -h they are human-readable
        strings (e.g. '102G', '1.5M') instead. There is no separate text
        mode: -h changes the size values, not the output type.

        Filesystem is the drive name (e.g. '/' or 'C') and MountedOn is the
        drive root (e.g. '/' or 'C:\'). The filesystem type is resolved from
        /proc/self/mountinfo on Linux and is 'unknown' elsewhere or when it
        cannot be determined.

        Without arguments, all mounted FileSystem drives with a reported
        capacity are shown. -a also includes drives with no capacity reported
        (Size 0). -T adds a Type property. -t <type> keeps only drives whose
        filesystem type matches (case-insensitive). A positional path or
        drive name (e.g. df /, df C:) filters to the drive that contains it;
        a value matching no drive produces no output.

        Flags are parsed manually because PowerShell parameter binding is
        case-insensitive: -T (show type) and -t <type> (filter by type)
        would collide as aliases on one parameter set.
    .EXAMPLE
        df
    .EXAMPLE
        df -h
    .EXAMPLE
        df -h -T
    .EXAMPLE
        df -t ext4
    .EXAMPLE
        df /
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline)]
        [string[]]$Path,

        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Rest
    )

    begin {
        # Parse flags from $Rest. Tokens starting with '-' are flags;
        # anything else is a positional path. Bundled flags (-hT, -ht)
        # are expanded character by character; lowercase 't' consumes the
        # next token as its value, uppercase 'T' is the show-type switch.
        $humanReadable = $false
        $showType = $false
        $all = $false
        $fileSystemType = $null
        $positional = [System.Collections.Generic.List[string]]::new()

        $tokens = [System.Collections.Generic.List[string]]::new()
        if ($Rest) { $tokens.AddRange([string[]]$Rest) }
        for ($i = 0; $i -lt $tokens.Count; $i++) {
            $token = $tokens[$i]
            if ($token -match '^-[a-zA-Z]' -and $token.Length -ge 2) {
                $chars = $token.Substring(1).ToCharArray()
                $consumedNext = $false
                foreach ($ch in $chars) {
                    switch -CaseSensitive ($ch) {
                        'h' { $humanReadable = $true }
                        'T' { $showType = $true }
                        'a' { $all = $true }
                        't' {
                            if ($i + 1 -lt $tokens.Count) {
                                $fileSystemType = $tokens[$i + 1]
                                $consumedNext = $true
                            } else {
                                Write-Error "df: option requires an argument -- 't'"
                            }
                        }
                        default {
                            Write-Error "df: invalid option -- '$ch'"
                        }
                    }
                }
                if ($consumedNext) { $i++ }
            } else {
                $positional.Add($token)
            }
        }

        $firstProcess = $true

        function Format-DfSize {
            param([long]$Size)

            if ($Size -ge 1TB) {
                return '{0:F1}T' -f ($Size / 1TB)
            } elseif ($Size -ge 1GB) {
                return '{0:F1}G' -f ($Size / 1GB)
            } elseif ($Size -ge 1MB) {
                return '{0:F1}M' -f ($Size / 1MB)
            } elseif ($Size -ge 1KB) {
                return '{0:F1}K' -f ($Size / 1KB)
            } else {
                return "$Size"
            }
        }

        function Get-DfFileSystemType {
            param([string]$Root)

            if ($IsLinux -and (Test-Path -LiteralPath '/proc/self/mountinfo')) {
                foreach ($line in Get-Content -LiteralPath '/proc/self/mountinfo') {
                    # Format: id parent major:minor root mountpoint options - fstype source superoptions
                    $parts = $line -split '\s+'
                    if ($parts.Count -ge 5 -and $parts[4] -eq $Root) {
                        $afterDash = $line.Substring($line.IndexOf(' - ') + 3)
                        return ($afterDash -split '\s+')[0]
                    }
                }
            }
            return 'unknown'
        }

        function Get-DfDrive {
            param([string]$Filter)

            $drives = @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)

            if (-not $all) {
                $drives = @($drives | Where-Object { $_.Free -ne $null -and $_.Used -ne $null -and ($_.Used + $_.Free) -gt 0 })
            }

            if ($Filter) {
                $match = $null
                foreach ($drive in $drives) {
                    $root = $drive.Root
                    $isMatch = $false
                    if ($Filter -eq $drive.Name -or $Filter -eq "$($drive.Name):" -or $Filter -eq "$($drive.Name)\" -or $Filter -eq "$($drive.Name):\") {
                        $isMatch = $true
                    } elseif ($root -and ($Filter -eq $root -or $Filter.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase))) {
                        $isMatch = $true
                    }
                    if ($isMatch -and (-not $match -or $root.Length -gt $match.Root.Length)) {
                        $match = $drive
                    }
                }
                if ($match) { return @($match) }
                return @()
            }

            return $drives
        }
    }

    process {
        $filters = @()
        if ($Path -and $Path.Count -gt 0) {
            $filters += $Path
        }
        if ($firstProcess -and $positional.Count -gt 0) {
            $filters += $positional
        }
        $firstProcess = $false

        if ($filters.Count -eq 0) {
            $filters = @($null)
        }

        foreach ($filter in $filters) {
            $drives = @(Get-DfDrive -Filter $filter)

            if ($filter -and $drives.Count -eq 0) {
                Write-Error "df: no such file or directory: '$filter'"
                continue
            }

            foreach ($drive in $drives) {
                $used = [long]($drive.Used ?? 0)
                $free = [long]($drive.Free ?? 0)
                $size = $used + $free
                $usePercent = if ($size -gt 0) { [math]::Round(($used / $size) * 100, 1) } else { 0 }

                $type = Get-DfFileSystemType -Root $drive.Root

                if ($fileSystemType -and $type -ne $fileSystemType) {
                    continue
                }

                $props = [ordered]@{
                    Filesystem = $drive.Name
                    Size       = if ($humanReadable) { Format-DfSize -Size $size } else { $size }
                    Used       = if ($humanReadable) { Format-DfSize -Size $used } else { $used }
                    Avail      = if ($humanReadable) { Format-DfSize -Size $free } else { $free }
                    UsePercent = $usePercent
                    MountedOn  = $drive.Root
                }
                if ($showType) {
                    $props['Type'] = $type
                }

                [PSCustomObject]$props
            }
        }
    }
}
