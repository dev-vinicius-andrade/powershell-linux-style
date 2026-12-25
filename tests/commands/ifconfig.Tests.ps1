BeforeAll {
    . "$PSScriptRoot/../../src/commands/ifconfig.ps1"

    # Stubs so Mock has commands to bind on non-Windows hosts.
    if (-not (Get-Command Get-NetAdapter -ErrorAction SilentlyContinue)) {
        function Get-NetAdapter { param() }
    }
    if (-not (Get-Command Get-NetIPAddress -ErrorAction SilentlyContinue)) {
        function Get-NetIPAddress { param() }
    }
    if (-not (Get-Command Get-NetIPInterface -ErrorAction SilentlyContinue)) {
        function Get-NetIPInterface { param() }
    }

    $script:adapters = @(
        [PSCustomObject]@{
            Name = 'eth0'; InterfaceIndex = 10; Status = 'Up'
            MacAddress = 'AA-BB-CC-00-11-22'; DriverVersion = '1.2.3'
            DriverDescription = 'Test NIC'; DriverDate = [datetime]'2024-01-01'
        }
        [PSCustomObject]@{
            Name = 'eth1'; InterfaceIndex = 11; Status = 'Down'
            MacAddress = 'AA-BB-CC-00-11-33'; DriverVersion = '2.0.0'
            DriverDescription = 'Down NIC'; DriverDate = [datetime]'2023-06-01'
        }
        [PSCustomObject]@{
            Name = 'wlan0'; InterfaceIndex = 12; Status = 'Up'
            MacAddress = 'AA-BB-CC-00-11-44'; DriverVersion = '3.1.0'
            DriverDescription = 'Wi-Fi NIC'; DriverDate = [datetime]'2024-03-01'
        }
        [PSCustomObject]@{
            Name = 'eth2'; InterfaceIndex = 13; Status = 'Up'
            MacAddress = 'AA-BB-CC-00-11-55'; DriverVersion = '1.0.0'
            DriverDescription = 'No-address NIC'; DriverDate = [datetime]'2022-01-01'
        }
    )

    $script:ips = @(
        [PSCustomObject]@{ InterfaceIndex = 10; InterfaceAlias = 'eth0'; IPAddress = '192.168.1.10'; PrefixLength = 24; AddressFamily = 'IPv4' }
        [PSCustomObject]@{ InterfaceIndex = 10; InterfaceAlias = 'eth0'; IPAddress = 'fe80::1'; PrefixLength = 64; AddressFamily = 'IPv6' }
        [PSCustomObject]@{ InterfaceIndex = 11; InterfaceAlias = 'eth1'; IPAddress = '192.168.2.10'; PrefixLength = 24; AddressFamily = 'IPv4' }
        [PSCustomObject]@{ InterfaceIndex = 12; InterfaceAlias = 'wlan0'; IPAddress = '10.0.0.5'; PrefixLength = 8; AddressFamily = 'IPv4' }
    )

    $script:ipInterfaces = @(
        [PSCustomObject]@{ InterfaceIndex = 10; MtuSize = 1500 }
        [PSCustomObject]@{ InterfaceIndex = 11; MtuSize = 1500 }
        [PSCustomObject]@{ InterfaceIndex = 12; MtuSize = 9000 }
        [PSCustomObject]@{ InterfaceIndex = 13; MtuSize = 1500 }
    )

    function Mock-IfconfigData {
        Mock Get-NetAdapter { $script:adapters }
        Mock Get-NetIPAddress { $script:ips }
        Mock Get-NetIPInterface { $script:ipInterfaces }
    }
}

Describe 'ifconfig' {
    BeforeEach { Mock-IfconfigData }

    It 'lists UP interfaces by default' {
        $result = @(ifconfig)
        $names = @($result.Interface | Sort-Object -Unique)
        $names | Should -Contain 'eth0'
        $names | Should -Contain 'wlan0'
        $names | Should -Not -Contain 'eth1'
    }

    It 'default excludes interfaces with no addresses' {
        $result = @(ifconfig)
        @($result.Interface) | Should -Not -Contain 'eth2'
    }

    It '-a includes down interfaces' {
        $result = @(ifconfig -a)
        @($result.Interface) | Should -Contain 'eth1'
        @($result.Interface) | Should -Contain 'eth0'
    }

    It '-a includes UP interfaces with no addresses' {
        $result = @(ifconfig -a)
        @($result.Interface) | Should -Contain 'eth2'
    }

    It 'output objects have Interface, Status and IPAddress properties' {
        $result = @(ifconfig)
        $result.Count | Should -BeGreaterThan 0
        foreach ($row in $result) {
            $row.PSObject.Properties.Name | Should -Contain 'Interface'
            $row.PSObject.Properties.Name | Should -Contain 'Status'
            $row.PSObject.Properties.Name | Should -Contain 'IPAddress'
            $row.PSObject.Properties.Name | Should -Contain 'MAC'
            $row.PSObject.Properties.Name | Should -Contain 'PrefixLength'
            $row.PSObject.Properties.Name | Should -Contain 'MTU'
        }
    }

    It 'default returns one row per address' {
        $result = @(ifconfig eth0)
        $result.Count | Should -Be 2
        @($result.IPAddress) | Should -Contain '192.168.1.10'
        @($result.IPAddress) | Should -Contain 'fe80::1'
    }

    It '-s outputs one line per interface' {
        $result = @(ifconfig -s -a)
        $result.Count | Should -Be 4
        foreach ($line in $result) { ($line -is [string]) | Should -BeTrue }
        @($result | Where-Object { $_ -match '^eth0:' }).Count | Should -Be 1
        @($result | Where-Object { $_ -match '^eth1:' }).Count | Should -Be 1
    }

    It '-s default shows only UP interfaces with addresses' {
        $result = @(ifconfig -s)
        $result.Count | Should -Be 2
        @($result | Where-Object { $_ -match '^eth0:' }).Count | Should -Be 1
        @($result | Where-Object { $_ -match '^wlan0:' }).Count | Should -Be 1
    }

    It '-s lines include address and prefix' {
        $result = @(ifconfig -s eth0)
        $result.Count | Should -Be 1
        $result[0] | Should -Match '192\.168\.1\.10/24'
    }

    It '-v includes MAC and MTU' {
        $result = @(ifconfig -v eth0)
        $result.Count | Should -BeGreaterThan 0
        $result[0].MAC | Should -Be 'AA-BB-CC-00-11-22'
        $result[0].MTU | Should -Be 1500
    }

    It '-v includes driver details' {
        $result = @(ifconfig -v eth0)
        $result[0].PSObject.Properties.Name | Should -Contain 'DriverVersion'
        $result[0].PSObject.Properties.Name | Should -Contain 'DriverDescription'
        $result[0].DriverVersion | Should -Be '1.2.3'
        $result[0].DriverDescription | Should -Be 'Test NIC'
    }

    It 'positional name filters to one interface' {
        $result = @(ifconfig eth0)
        $result.Count | Should -BeGreaterThan 0
        @($result.Interface | Sort-Object -Unique) | Should -Be @('eth0')
    }

    It 'positional name is case-insensitive' {
        $result = @(ifconfig ETH0)
        $result.Count | Should -BeGreaterThan 0
        @($result.Interface | Sort-Object -Unique) | Should -Be @('eth0')
    }

    It 'nonexistent interface returns nothing' {
        $result = @(ifconfig ThisInterfaceDoesNotExist12345)
        $result | Should -BeNullOrEmpty
        { ifconfig ThisInterfaceDoesNotExist12345 } | Should -Not -Throw
    }

    It 'pipeline input works' {
        $result = @('eth0' | ifconfig)
        $result.Count | Should -BeGreaterThan 0
        @($result.Interface | Sort-Object -Unique) | Should -Be @('eth0')
    }

    It 'pipeline input with multiple names works' {
        $result = @('eth0', 'wlan0' | ifconfig)
        @($result.Interface | Sort-Object -Unique) | Should -Be @('eth0', 'wlan0')
    }

    It 'empty / no-match returns nothing' {
        $result = @(ifconfig 'no-such-iface-xyz')
        $result | Should -BeNullOrEmpty
    }

    It '-a with a name filter still filters' {
        $result = @(ifconfig -a eth1)
        $result.Count | Should -Be 1
        $result[0].Interface | Should -Be 'eth1'
        $result[0].Status | Should -Be 'Down'
    }
}
