BeforeAll {
    . "$PSScriptRoot/../../src/commands/ip.ps1"

    # Stubs so Mock has a command to replace on platforms without NetTCPIP.
    function Get-NetAdapter { }
    function Get-NetIPAddress { }
    function Get-NetRoute { }

    $script:mockAdapters = @(
        [PSCustomObject]@{ Name = 'eth0'; InterfaceAlias = 'eth0'; Status = 'Up';   MacAddress = '00:11:22:33:44:55' }
        [PSCustomObject]@{ Name = 'eth1'; InterfaceAlias = 'eth1'; Status = 'Down'; MacAddress = '00:11:22:33:44:66' }
    )
    $script:mockIps = @(
        [PSCustomObject]@{ InterfaceAlias = 'eth0'; IPAddress = '192.168.1.10'; AddressFamily = 'IPv4'; PrefixLength = 24 }
        [PSCustomObject]@{ InterfaceAlias = 'eth0'; IPAddress = 'fe80::1';     AddressFamily = 'IPv6'; PrefixLength = 64 }
        [PSCustomObject]@{ InterfaceAlias = 'eth1'; IPAddress = '10.0.0.5';      AddressFamily = 'IPv4'; PrefixLength = 8 }
    )
    $script:mockRoutes = @(
        [PSCustomObject]@{ DestinationPrefix = '0.0.0.0/0';       NextHop = '192.168.1.1'; InterfaceAlias = 'eth0'; RouteMetric = 100; AddressFamily = 'IPv4' }
        [PSCustomObject]@{ DestinationPrefix = '::/0';           NextHop = 'fe80::1';     InterfaceAlias = 'eth0'; RouteMetric = 256; AddressFamily = 'IPv6' }
        [PSCustomObject]@{ DestinationPrefix = '192.168.1.0/24'; NextHop = '0.0.0.0';     InterfaceAlias = 'eth0'; RouteMetric = 256; AddressFamily = 'IPv4' }
    )
}

Describe 'ip addr' {
    BeforeEach {
        Mock Get-NetAdapter { $script:mockAdapters }
        Mock Get-NetIPAddress { $script:mockIps }
        Mock Get-NetRoute { $script:mockRoutes }
    }
    It 'lists interfaces with addresses' {
        $result = @(ip addr)
        $result.Count | Should -Be 3
        $result[0].Interface | Should -Be 'eth0'
    }

    It 'outputs objects with Interface, IPAddress, PrefixLength, Status and MAC' {
        $result = @(ip addr)
        $result[0].PSObject.Properties.Name | Should -Contain 'Interface'
        $result[0].PSObject.Properties.Name | Should -Contain 'IPAddress'
        $result[0].PSObject.Properties.Name | Should -Contain 'PrefixLength'
        $result[0].PSObject.Properties.Name | Should -Contain 'Status'
        $result[0].PSObject.Properties.Name | Should -Contain 'MAC'
        $result[0].IPAddress | Should -Be '192.168.1.10'
        $result[0].PrefixLength | Should -Be 24
        $result[0].Status | Should -Be 'Up'
        $result[0].MAC | Should -Be '00:11:22:33:44:55'
    }

    It '-4 filters IPv4 only' {
        $result = @(ip -4 addr)
        $result.Count | Should -Be 2
        $result | ForEach-Object { $_.IPAddress | Should -Not -Match ':' }
    }

    It '-6 filters IPv6 only' {
        $result = @(ip -6 addr)
        $result.Count | Should -Be 1
        $result[0].IPAddress | Should -Be 'fe80::1'
    }

    It '-brief outputs one line per interface' {
        $result = @(ip -brief addr)
        # eth0 (2 addresses) + eth1 (1 address) = 2 lines, not 3
        $result.Count | Should -Be 2
        $result[0] | Should -Match '^eth0\s+Up\s+192\.168\.1\.10/24'
        $result[0] | Should -Match 'fe80::1/64'
        $result[1] | Should -Match '^eth1\s+Down\s+10\.0\.0\.5/8'
    }
}

Describe 'ip link' {
    BeforeEach {
        Mock Get-NetAdapter { $script:mockAdapters }
        Mock Get-NetIPAddress { $script:mockIps }
        Mock Get-NetRoute { $script:mockRoutes }
    }
    It 'lists interfaces' {
        $result = @(ip link)
        $result.Count | Should -Be 2
        $result[0].Interface | Should -Be 'eth0'
        $result[1].Interface | Should -Be 'eth1'
    }

    It 'outputs objects with Interface, Status and MAC' {
        $result = @(ip link)
        $result[0].Status | Should -Be 'Up'
        $result[0].MAC | Should -Be '00:11:22:33:44:55'
        $result[1].Status | Should -Be 'Down'
    }

    It '-brief outputs one line per interface' {
        $result = @(ip -brief link)
        $result.Count | Should -Be 2
        $result[0] | Should -Match '^eth0\s+Up\s+00:11:22:33:44:55'
        $result[1] | Should -Match '^eth1\s+Down\s+00:11:22:33:44:66'
    }
}

Describe 'ip route' {
    BeforeEach {
        Mock Get-NetAdapter { $script:mockAdapters }
        Mock Get-NetIPAddress { $script:mockIps }
        Mock Get-NetRoute { $script:mockRoutes }
    }
    It 'lists routes' {
        $result = @(ip route)
        $result.Count | Should -Be 3
        $result[0].DestinationPrefix | Should -Be '0.0.0.0/0'
        $result[0].NextHop | Should -Be '192.168.1.1'
        $result[0].Interface | Should -Be 'eth0'
    }

    It '-4 filters IPv4 routes only' {
        $result = @(ip -4 route)
        $result.Count | Should -Be 2
        $result | ForEach-Object { $_.AddressFamily | Should -Be 'IPv4' }
    }

    It '-6 filters IPv6 routes only' {
        $result = @(ip -6 route)
        $result.Count | Should -Be 1
        $result[0].DestinationPrefix | Should -Be '::/0'
    }

    It '-brief outputs one line per route' {
        $result = @(ip -brief route)
        $result.Count | Should -Be 3
        $result[0] | Should -Match '^0\.0\.0\.0/0 via 192\.168\.1\.1 dev eth0'
    }
}

Describe 'ip default and errors' {
    BeforeEach {
        Mock Get-NetAdapter { $script:mockAdapters }
        Mock Get-NetIPAddress { $script:mockIps }
        Mock Get-NetRoute { $script:mockRoutes }
    }
    It 'default (no subcommand) shows interfaces with addresses' {
        $result = @(ip)
        $result.Count | Should -Be 3
        $result[0].Interface | Should -Be 'eth0'
        $result[0].IPAddress | Should -Be '192.168.1.10'
    }

    It 'nonexistent subcommand produces an error' {
        $result = @(ip bogus 2>&1)
        $result.Count | Should -BeGreaterThan 0
        ($result | Out-String) | Should -Match 'unknown subcommand'
    }

    It 'pipeline input works' {
        $result = @('addr' | ip)
        $result.Count | Should -Be 3
        $result[0].Interface | Should -Be 'eth0'
    }

    It 'pipeline input works for link' {
        $result = @('link' | ip)
        $result.Count | Should -Be 2
        $result[0].Interface | Should -Be 'eth0'
    }
}
