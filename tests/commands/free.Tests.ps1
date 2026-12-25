BeforeAll {
    $repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    . "$repoRoot/src/commands/free.ps1"

    # Parse a free output line into label + numeric fields.
    function Get-FreeRow {
        param([string]$Line)
        $parts = $Line -split '\s+'
        return @{ Label = $parts[0]; Values = @($parts[1..($parts.Count - 1)]) }
    }
    function Get-FreeMemRow {
        param([string[]]$Output)
        return ($Output | Where-Object { $_ -match '^\s*Mem:' } | Select-Object -First 1)
    }
    function Get-FreeSwapRow {
        param([string[]]$Output)
        return ($Output | Where-Object { $_ -match '^\s*Swap:' } | Select-Object -First 1)
    }
}

Describe 'free' {
    It 'prints a header plus Mem and Swap rows' {
        $output = @(free)
        $output.Count | Should -Be 3
        $output[0] | Should -Match 'total'
        $output[0] | Should -Match 'used'
        $output[0] | Should -Match 'free'
        $output[0] | Should -Match 'shared'
        $output[0] | Should -Match 'buff/cache'
        $output[0] | Should -Match 'available'
        (Get-FreeMemRow $output) | Should -Not -BeNullOrEmpty
        (Get-FreeSwapRow $output) | Should -Not -BeNullOrEmpty
    }

    It 'Mem row has six numeric values and total is positive' {
        $row = Get-FreeRow (Get-FreeMemRow @(free))
        $row.Values.Count | Should -Be 6
        foreach ($v in $row.Values) { $v | Should -Match '^\d+$' }
        [long]$row.Values[0] | Should -BeGreaterThan 0
    }

    It 'Mem row satisfies used + free + buff/cache == total' {
        $row = Get-FreeRow (Get-FreeMemRow @(free))
        $total = [long]$row.Values[0]; $used = [long]$row.Values[1]
        $freeVal = [long]$row.Values[2]; $buff = [long]$row.Values[4]
        ($used + $freeVal + $buff) | Should -Be $total
    }

    It 'Mem row values are non-negative and available does not exceed total' {
        $row = Get-FreeRow (Get-FreeMemRow @(free))
        foreach ($v in $row.Values) { [long]$v | Should -BeGreaterOrEqual 0 }
        [long]$row.Values[5] | Should -BeLessOrEqual ([long]$row.Values[0])
    }

    It 'Swap row has three numeric values' {
        $row = Get-FreeRow (Get-FreeSwapRow @(free))
        $row.Values.Count | Should -Be 3
        foreach ($v in $row.Values) { $v | Should -Match '^\d+$' }
        ([long]$row.Values[0] - [long]$row.Values[1]) | Should -Be ([long]$row.Values[2])
    }

    It '-b reports bytes: total is about 1024x the -k total' {
        $bytes = [long]((Get-FreeRow (Get-FreeMemRow @(free -b))).Values[0])
        $kib = [long]((Get-FreeRow (Get-FreeMemRow @(free -k))).Values[0])
        $bytes | Should -BeGreaterThan 0
        [Math]::Abs($bytes - $kib * 1024) | Should -BeLessOrEqual 1023
    }

    It '-k is the default unit' {
        # Memory changes between calls, so compare header and total column only.
        $default = @(free)
        $kib = @(free -k)
        $default[0] | Should -Be $kib[0]
        (Get-FreeRow (Get-FreeMemRow $default)).Values[0] |
            Should -Be (Get-FreeRow (Get-FreeMemRow $kib)).Values[0]
    }

    It '-m total is about 1024x smaller than -k total' {
        $kib = [long]((Get-FreeRow (Get-FreeMemRow @(free -k))).Values[0])
        $mib = [long]((Get-FreeRow (Get-FreeMemRow @(free -m))).Values[0])
        $mib | Should -BeGreaterThan 0
        [Math]::Abs($kib - $mib * 1024) | Should -BeLessOrEqual 1023
    }

    It '-g total is about 1024x smaller than -m total' {
        $mib = [long]((Get-FreeRow (Get-FreeMemRow @(free -m))).Values[0])
        $gib = [long]((Get-FreeRow (Get-FreeMemRow @(free -g))).Values[0])
        $gib | Should -BeGreaterOrEqual 0
        [Math]::Abs($mib - $gib * 1024) | Should -BeLessOrEqual 1023
    }

    It '-h uses human-readable suffixes' {
        $output = @(free -h)
        $row = Get-FreeRow (Get-FreeMemRow $output)
        foreach ($v in $row.Values) { $v | Should -Match '^\d+(\.\d+)?(Ki|Mi|Gi|Ti|Pi|Ei)?$|^\d+$' }
        ($row.Values -join ' ') | Should -Match 'Ki|Mi|Gi|Ti'
    }

    It 'last unit flag wins' {
        # Compare total column only: live memory changes between calls.
        $mkTotal = (Get-FreeRow (Get-FreeMemRow @(free -m -k))).Values[0]
        $kTotal = (Get-FreeRow (Get-FreeMemRow @(free -k))).Values[0]
        $mkTotal | Should -Be $kTotal
        $mgTotal = (Get-FreeRow (Get-FreeMemRow @(free -k -m))).Values[0]
        $mTotal = (Get-FreeRow (Get-FreeMemRow @(free -m))).Values[0]
        $mgTotal | Should -Be $mTotal
    }

    It '-t adds a Total row summing Mem and Swap' {
        $output = @(free -t)
        $output.Count | Should -Be 4
        $totalRow = $output | Where-Object { $_ -match '^\s*Total:' }
        $totalRow | Should -Not -BeNullOrEmpty
        $t = Get-FreeRow $totalRow
        $mem = Get-FreeRow (Get-FreeMemRow $output)
        $swap = Get-FreeRow (Get-FreeSwapRow $output)
        [long]$t.Values[0] | Should -Be ([long]$mem.Values[0] + [long]$swap.Values[0])
        [long]$t.Values[1] | Should -Be ([long]$mem.Values[1] + [long]$swap.Values[1])
        [long]$t.Values[2] | Should -Be ([long]$mem.Values[2] + [long]$swap.Values[2])
    }

    It 'without -t there is no Total row' {
        @(free) | Where-Object { $_ -match '^\s*Total:' } | Should -BeNullOrEmpty
    }

    It '-s warns unsupported and still prints once' {
        $output = @(free -s 2 -WarningVariable wv)
        $output.Count | Should -Be 3
        ($wv -join ' ') | Should -Match 'not supported'
    }

    It '-s2 attached form warns and prints once' {
        $output = @(free -s2 -WarningVariable wv)
        $output.Count | Should -Be 3
        ($wv -join ' ') | Should -Match 'not supported'
    }

    It '-s without an argument errors and prints nothing' {
        $output = @(free -s -ErrorVariable ev)
        $output.Count | Should -Be 0
        ($ev -join ' ') | Should -Match 'requires an argument'
    }

    It '-s with a non-numeric interval errors' {
        $output = @(free -s abc -ErrorVariable ev)
        $output.Count | Should -Be 0
        ($ev -join ' ') | Should -Match 'invalid interval'
    }

    It 'unknown flag errors and prints nothing' {
        $output = @(free -z -ErrorVariable ev)
        $output.Count | Should -Be 0
        ($ev -join ' ') | Should -Match 'invalid option'
    }

    It 'accepts pipeline input and prints the table once' {
        $output = @('ignored' | free)
        $output.Count | Should -Be 3
        (Get-FreeMemRow $output) | Should -Not -BeNullOrEmpty
    }

    It 'bundled -ht prints human-readable values with a Total row' {
        $output = @(free -ht)
        $output.Count | Should -Be 4
        ($output | Where-Object { $_ -match '^\s*Total:' }) | Should -Not -BeNullOrEmpty
        $row = Get-FreeRow (Get-FreeMemRow $output)
        ($row.Values -join ' ') | Should -Match 'Ki|Mi|Gi|Ti'
    }
}
