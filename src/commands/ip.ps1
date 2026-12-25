function ip {
    <#
    .SYNOPSIS
        Linux-style ip for PowerShell.
    .DESCRIPTION
        Wraps Get-NetAdapter, Get-NetIPAddress and Get-NetRoute with GNU ip
        subcommands and flags. Subcommands: addr (default), link, route.
        Outputs objects by default so downstream piping works; -brief
        outputs one text line per interface instead.
    .EXAMPLE
        ip
    .EXAMPLE
        ip addr
    .EXAMPLE
        ip link
    .EXAMPLE
        ip route
    .EXAMPLE
        ip -brief addr
    .EXAMPLE
        ip -4 addr
    .EXAMPLE
        ip -6 link
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline, ValueFromRemainingArguments)]
        [string[]]$Subcommand,

        [switch]$Brief,

        [Alias('4')]
        [switch]$IPv4Only,

        [Alias('6')]
        [switch]$IPv6Only
    )

    process {
        # Resolve subcommand: first positional/piped token, default to addr.
        # -4 / -6 are numeric aliases, which PowerShell only binds reliably
        # in first position, so scan the token list for them as well.
        $cmd = 'addr'
        $filterInterface = $null
        $positional = @()
        if ($Subcommand) {
            foreach ($token in $Subcommand) {
                switch -Regex ($token) {
                    '^-4$' { $IPv4Only = $true; continue }
                    '^-6$' { $IPv6Only = $true; continue }
                    '^-brief$' { $Brief = $true; continue }
                    default { $positional += $token }
                }
            }
        }
        if ($positional.Count -gt 0) {
            $cmd = $positional[0].ToLowerInvariant()
            if ($positional.Count -gt 1) {
                $filterInterface = $positional[1]
            }
        }

        if ($cmd -notin @('addr', 'link', 'route')) {
            Write-Error "ip: unknown subcommand '$cmd'"
            return
        }

        # Family filter: only when exactly one of -4 / -6 is given.
        $family = $null
        if ($IPv4Only -and -not $IPv6Only) { $family = 'IPv4' }
        elseif ($IPv6Only -and -not $IPv4Only) { $family = 'IPv6' }

        switch ($cmd) {
            'addr' {
                if (-not (Get-Command Get-NetIPAddress -ErrorAction SilentlyContinue)) {
                    Write-Error 'ip: Get-NetIPAddress not available on this platform'
                    return
                }
                $ips = @(Get-NetIPAddress -ErrorAction SilentlyContinue)
                if ($family) {
                    $ips = @($ips | Where-Object { $_.AddressFamily -eq $family })
                }
                if ($filterInterface) {
                    $ips = @($ips | Where-Object { $_.InterfaceAlias -eq $filterInterface })
                }

                $adapters = @()
                if (Get-Command Get-NetAdapter -ErrorAction SilentlyContinue) {
                    $adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue)
                }
                $adapterByAlias = @{}
                foreach ($a in $adapters) {
                    $key = $a.InterfaceAlias
                    if (-not $key) { $key = $a.Name }
                    if ($key) { $adapterByAlias[$key] = $a }
                }

                if ($Brief) {
                    # One line per interface: name, status, then addr/prefix pairs.
                    $seen = @{}
                    foreach ($group in ($ips | Group-Object -Property InterfaceAlias)) {
                        $name = $group.Name
                        if (-not $name) { continue }
                        $seen[$name] = $true
                        $adapter = $adapterByAlias[$name]
                        $status = if ($adapter) { $adapter.Status } else { 'Unknown' }
                        $addrs = ($group.Group | ForEach-Object { "$($_.IPAddress)/$($_.PrefixLength)" }) -join ' '
                        "$name $status $addrs"
                    }
                    # Interfaces with no (matching) addresses still get a line.
                    foreach ($a in $adapters) {
                        $name = $a.InterfaceAlias
                        if (-not $name) { $name = $a.Name }
                        if ($name -and -not $seen.ContainsKey($name)) {
                            if ($filterInterface -and $name -ne $filterInterface) { continue }
                            "$name $($a.Status)"
                        }
                    }
                    return
                }

                foreach ($ipEntry in $ips) {
                    $name = $ipEntry.InterfaceAlias
                    $adapter = $adapterByAlias[$name]
                    [PSCustomObject]@{
                        Interface     = $name
                        IPAddress     = $ipEntry.IPAddress
                        PrefixLength = $ipEntry.PrefixLength
                        Status        = if ($adapter) { $adapter.Status } else { 'Unknown' }
                        MAC           = if ($adapter) { $adapter.MacAddress } else { $null }
                    }
                }
            }

            'link' {
                if (-not (Get-Command Get-NetAdapter -ErrorAction SilentlyContinue)) {
                    Write-Error 'ip: Get-NetAdapter not available on this platform'
                    return
                }
                $adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue)
                if ($filterInterface) {
                    $adapters = @($adapters | Where-Object { $_.Name -eq $filterInterface -or $_.InterfaceAlias -eq $filterInterface })
                }
                if ($Brief) {
                    foreach ($a in $adapters) {
                        $name = $a.InterfaceAlias
                        if (-not $name) { $name = $a.Name }
                        "$name $($a.Status) $($a.MacAddress)"
                    }
                    return
                }
                foreach ($a in $adapters) {
                    $name = $a.InterfaceAlias
                    if (-not $name) { $name = $a.Name }
                    [PSCustomObject]@{
                        Interface = $name
                        Status    = $a.Status
                        MAC       = $a.MacAddress
                    }
                }
            }

            'route' {
                if (-not (Get-Command Get-NetRoute -ErrorAction SilentlyContinue)) {
                    Write-Error 'ip: Get-NetRoute not available on this platform'
                    return
                }
                $routes = @(Get-NetRoute -ErrorAction SilentlyContinue)
                if ($family) {
                    $routes = @($routes | Where-Object { $_.AddressFamily -eq $family })
                }
                if ($filterInterface) {
                    $routes = @($routes | Where-Object { $_.InterfaceAlias -eq $filterInterface })
                }
                if ($Brief) {
                    foreach ($r in $routes) {
                        if ($r.NextHop -and $r.NextHop -ne '0.0.0.0' -and $r.NextHop -ne '::') {
                            "$($r.DestinationPrefix) via $($r.NextHop) dev $($r.InterfaceAlias) metric $($r.RouteMetric)"
                        } else {
                            "$($r.DestinationPrefix) dev $($r.InterfaceAlias) metric $($r.RouteMetric)"
                        }
                    }
                    return
                }
                foreach ($r in $routes) {
                    [PSCustomObject]@{
                        DestinationPrefix = $r.DestinationPrefix
                        NextHop            = $r.NextHop
                        Interface         = $r.InterfaceAlias
                        RouteMetric       = $r.RouteMetric
                        AddressFamily     = $r.AddressFamily
                    }
                }
            }
        }
    }
}
