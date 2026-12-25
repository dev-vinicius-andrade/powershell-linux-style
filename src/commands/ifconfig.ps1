function ifconfig {
    <#
    .SYNOPSIS
        Linux-style ifconfig for PowerShell.
    .DESCRIPTION
        Wraps Get-NetAdapter and Get-NetIPAddress with GNU ifconfig flag names.
        By default shows only UP interfaces that have addresses. Use -a to
        show all interfaces (including down), -s for a one-line-per-interface
        text summary, and -v for verbose output including MAC, MTU and driver
        details. Outputs custom objects by default so downstream piping
        works; -s outputs text lines instead. A positional interface name
        filters to that interface; a nonexistent name returns nothing.
    .EXAMPLE
        ifconfig
    .EXAMPLE
        ifconfig -a
    .EXAMPLE
        ifconfig -s
    .EXAMPLE
        ifconfig -v eth0
    .EXAMPLE
        'eth0' | ifconfig
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline, ValueFromRemainingArguments)]
        [string[]]$InterfaceName,

        [Alias('a')]
        [switch]$All,

        [Alias('s')]
        [switch]$Short,

        [Alias('v')]
        [switch]$VerboseOutput
    )

    begin {
        $collected = @()
    }

    process {
        foreach ($name in $InterfaceName) {
            if ([string]::IsNullOrWhiteSpace($name)) { continue }
            $collected += $name
        }
    }

    end {
        if (-not (Get-Command Get-NetAdapter -ErrorAction SilentlyContinue)) {
            return
        }

        $adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue)
        if ($adapters.Count -eq 0) { return }

        # Positional / pipeline filter: case-insensitive, wildcard-aware.
        if ($collected.Count -gt 0) {
            $adapters = @($adapters | Where-Object {
                $n = $_.Name
                @($collected | Where-Object { $n -like $_ }).Count -gt 0
            })
            if ($adapters.Count -eq 0) { return }
        }

        # Addresses, grouped by interface index (fall back to alias).
        $ipsByIndex = @{}
        $ipsByAlias = @{}
        if (Get-Command Get-NetIPAddress -ErrorAction SilentlyContinue) {
            foreach ($ip in @(Get-NetIPAddress -ErrorAction SilentlyContinue)) {
                if ($null -ne $ip.InterfaceIndex) {
                    if (-not $ipsByIndex.ContainsKey($ip.InterfaceIndex)) {
                        $ipsByIndex[$ip.InterfaceIndex] = @()
                    }
                    $ipsByIndex[$ip.InterfaceIndex] += $ip
                }
                if ($ip.InterfaceAlias) {
                    if (-not $ipsByAlias.ContainsKey($ip.InterfaceAlias)) {
                        $ipsByAlias[$ip.InterfaceAlias] = @()
                    }
                    $ipsByAlias[$ip.InterfaceAlias] += $ip
                }
            }
        }

        # MTU via Get-NetIPInterface when available (Windows only).
        $mtuByIndex = @{}
        if (Get-Command Get-NetIPInterface -ErrorAction SilentlyContinue) {
            foreach ($iface in @(Get-NetIPInterface -ErrorAction SilentlyContinue)) {
                if ($null -ne $iface.InterfaceIndex -and $null -ne $iface.MtuSize) {
                    $mtuByIndex[$iface.InterfaceIndex] = $iface.MtuSize
                }
            }
        }

        foreach ($adapter in $adapters) {
            $ips = @()
            if ($null -ne $adapter.InterfaceIndex -and $ipsByIndex.ContainsKey($adapter.InterfaceIndex)) {
                $ips = @($ipsByIndex[$adapter.InterfaceIndex])
            } elseif ($adapter.Name -and $ipsByAlias.ContainsKey($adapter.Name)) {
                $ips = @($ipsByAlias[$adapter.Name])
            }

            $isUp = ($adapter.Status -eq 'Up')
            if (-not $All -and (-not $isUp -or $ips.Count -eq 0)) {
                continue
            }

            if ($Short) {
                $line = "$($adapter.Name): $($adapter.Status)"
                if ($ips.Count -gt 0) {
                    $addrText = @($ips | ForEach-Object {
                        if ($null -ne $_.PrefixLength) { "$($_.IPAddress)/$($_.PrefixLength)" }
                        else { "$($_.IPAddress)" }
                    }) -join ', '
                    $line = "$line $addrText"
                }
                $line
                continue
            }

            $mac = if ($adapter.PSObject.Properties['MacAddress']) { $adapter.MacAddress } else { $null }
            $mtu = if ($null -ne $adapter.InterfaceIndex -and $mtuByIndex.ContainsKey($adapter.InterfaceIndex)) {
                $mtuByIndex[$adapter.InterfaceIndex]
            } else { $null }

            if ($ips.Count -eq 0) {
                $row = [PSCustomObject]@{
                    Interface     = $adapter.Name
                    Status        = $adapter.Status
                    MAC            = $mac
                    IPAddress      = $null
                    PrefixLength   = $null
                    MTU            = $mtu
                }
                if ($VerboseOutput) {
                    $row | Add-Member -NotePropertyName DriverVersion -NotePropertyValue $(if ($adapter.PSObject.Properties['DriverVersion']) { $adapter.DriverVersion } else { $null })
                    $row | Add-Member -NotePropertyName DriverDescription -NotePropertyValue $(if ($adapter.PSObject.Properties['DriverDescription']) { $adapter.DriverDescription } else { $null })
                    $row | Add-Member -NotePropertyName DriverDate -NotePropertyValue $(if ($adapter.PSObject.Properties['DriverDate']) { $adapter.DriverDate } else { $null })
                }
                $row
            } else {
                foreach ($ip in $ips) {
                    $row = [PSCustomObject]@{
                        Interface     = $adapter.Name
                        Status        = $adapter.Status
                        MAC            = $mac
                        IPAddress      = $ip.IPAddress
                        PrefixLength   = $ip.PrefixLength
                        MTU            = $mtu
                    }
                    if ($VerboseOutput) {
                        $row | Add-Member -NotePropertyName DriverVersion -NotePropertyValue $(if ($adapter.PSObject.Properties['DriverVersion']) { $adapter.DriverVersion } else { $null })
                        $row | Add-Member -NotePropertyName DriverDescription -NotePropertyValue $(if ($adapter.PSObject.Properties['DriverDescription']) { $adapter.DriverDescription } else { $null })
                        $row | Add-Member -NotePropertyName DriverDate -NotePropertyValue $(if ($adapter.PSObject.Properties['DriverDate']) { $adapter.DriverDate } else { $null })
                    }
                    $row
                }
            }
        }
    }
}
