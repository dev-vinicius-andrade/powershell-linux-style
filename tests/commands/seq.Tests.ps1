BeforeAll {
    # Import the root module directly: seq is not yet listed in the psd1
    # FunctionsToExport (psd1 is not to be modified for this task).
    Import-Module "$PSScriptRoot/../../powershell-linux-style.psm1" -Force
}

Describe 'seq' {
    It 'prints 1..LAST for a single argument' {
        @(seq 5) | Should -Be @('1', '2', '3', '4', '5')
    }

    It 'prints FIRST..LAST for two arguments' {
        @(seq 3 6) | Should -Be @('3', '4', '5', '6')
    }

    It 'counts down when FIRST is greater than LAST' {
        @(seq 5 1) | Should -Be @('5', '4', '3', '2', '1')
    }

    It 'honors INCREMENT for three arguments' {
        @(seq 1 2 10) | Should -Be @('1', '3', '5', '7', '9')
    }

    It 'honors a negative increment' {
        @(seq 5 -1 1) | Should -Be @('5', '4', '3', '2', '1')
    }

    It 'prints negative numbers' {
        @(seq -3 3) | Should -Be @('-3', '-2', '-1', '0', '1', '2', '3')
    }

    It 'prints fractional steps without float artifacts' {
        @(seq 0 0.5 2) | Should -Be @('0', '0.5', '1', '1.5', '2')
    }

    It 'prints nothing when the increment moves away from LAST' {
        @(seq 1 -1 5).Count | Should -Be 0
    }

    It 'joins with a custom separator with -s' {
        $result = @(seq -s ',' 1 3)
        $result.Count | Should -Be 1
        $result[0] | Should -Be '1,2,3'
    }

    It 'pads with leading zeros to the width of LAST with -w' {
        $result = @(seq -w 1 100)
        $result.Count | Should -Be 100
        $result[0] | Should -Be '001'
        $result[1] | Should -Be '002'
        $result[-1] | Should -Be '100'
    }

    It 'formats with -f' {
        @(seq -f '%.2f' 1 3) | Should -Be @('1.00', '2.00', '3.00')
    }

    It 'formats fractional values with -f' {
        @(seq -f '%.2f' 1 0.5 2) | Should -Be @('1.00', '1.50', '2.00')
    }

    It 'zero-pads with -f %05d' {
        @(seq -f '%05d' 1 3) | Should -Be @('00001', '00002', '00003')
    }

    It 'errors on a non-numeric argument' {
        $result = @(seq 'a' 'b' -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
        { seq 'a' 'b' -ErrorAction Stop } | Should -Throw
    }

    It 'errors on a zero increment' {
        $result = @(seq 1 0 5 -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It 'errors with no arguments' {
        $result = @(seq -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It 'errors with too many arguments' {
        $result = @(seq 1 2 3 4 -ErrorAction SilentlyContinue)
        $result.Count | Should -Be 0
    }

    It 'accepts pipeline input as FIRST and LAST' {
        @(1, 5 | seq) | Should -Be @('1', '2', '3', '4', '5')
    }

    It 'accepts a single piped value as LAST' {
        @(5 | seq) | Should -Be @('1', '2', '3', '4', '5')
    }
}
