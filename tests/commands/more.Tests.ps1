Describe "more" {
    BeforeAll {
        . "$PSScriptRoot/../../src/commands/more.ps1"
    }

    It "pages pipeline string content to stdout via native more (non-TTY)" {
        $out = "alpha" | more
        ($out -join "") | Should -Match "alpha"
    }

    It "pages a file path argument" {
        $f = Join-Path $TestDrive "f1.txt"
        Set-Content -Path $f -Value "fileline"
        $out = more $f
        ($out -join "") | Should -Match "fileline"
    }

    It "pages multiple file paths" {
        $a = Join-Path $TestDrive "a.txt"
        $b = Join-Path $TestDrive "b.txt"
        Set-Content $a "aaa"; Set-Content $b "bbb"
        $out = more $a $b
        ($out -join "") | Should -Match "aaa"
        ($out -join "") | Should -Match "bbb"
    }

    It "delegates -c and -s to native binary args" {
        $echo = Join-Path $TestDrive "fake-more.sh"
        Set-Content $echo "#!/bin/sh`ncat > /dev/null`necho ARGS=`$*`n"
        # Native chmod can fail under a host-injected LD_LIBRARY_PATH; set mode via .NET.
        [System.IO.File]::SetUnixFileMode($echo, [System.IO.UnixFileMode]::UserExecute -bor [System.IO.UnixFileMode]::UserRead -bor [System.IO.UnixFileMode]::UserWrite -bor [System.IO.UnixFileMode]::GroupRead -bor [System.IO.UnixFileMode]::OtherRead)
        Mock Get-Command { [pscustomobject]@{ Source = $echo } } -ParameterFilter { $Name -eq 'more' }
        $out = "x" | more -ClearScreen -Squeeze
        ($out -join " ") | Should -Match "ARGS=-c -s"
    }

    It "falls back to builtin pager when no native binary" {
        Mock Get-Command { $null }
        Mock Out-Host { }
        "hello" | more
        Should -Invoke Out-Host -Times 1
    }

    It "empty input produces nothing and no hang" {
        Mock Get-Command { $null }
        Mock Out-Host { }
        $out = @() | more
        $out | Should -BeNullOrEmpty
    }

    It "returns content on the pipeline for path input" {
        $f = Join-Path $TestDrive "f2.txt"
        Set-Content $f "content"
        (more $f | Measure-Object).Count | Should -BeGreaterThan 0
    }

    It "-Squeeze alone passes -s" {
        $echo = Join-Path $TestDrive "fake-more2.sh"
        Set-Content $echo "#!/bin/sh`ncat > /dev/null`necho ARGS=`$*`n"
        # Native chmod can fail under a host-injected LD_LIBRARY_PATH; set mode via .NET.
        [System.IO.File]::SetUnixFileMode($echo, [System.IO.UnixFileMode]::UserExecute -bor [System.IO.UnixFileMode]::UserRead -bor [System.IO.UnixFileMode]::UserWrite -bor [System.IO.UnixFileMode]::GroupRead -bor [System.IO.UnixFileMode]::OtherRead)
        Mock Get-Command { [pscustomobject]@{ Source = $echo } } -ParameterFilter { $Name -eq 'more' }
        $out = "y" | more -Squeeze
        ($out -join " ") | Should -Match "ARGS=-s"
    }
}
