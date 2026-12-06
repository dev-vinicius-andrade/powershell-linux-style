BeforeAll {
    . "$PSScriptRoot/../../src/commands/wget.ps1"

    # Pick a free port
    $probe = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
    $probe.Start()
    $script:port = ($probe.LocalEndpoint -as [System.Net.IPEndPoint]).Port
    $probe.Stop()

    $script:state = [hashtable]::Synchronized(@{})
    $script:listener = [System.Net.HttpListener]::new()
    $script:listener.Prefixes.Add("http://127.0.0.1:$script:port/")
    $script:listener.Start()

    $serverScript = {
        param($listener, $state)
        while ($listener.IsListening) {
            try { $ctx = $listener.GetContext() } catch { break }
            $req = $ctx.Request
            $resp = $ctx.Response
            $bytes = [System.Text.Encoding]::UTF8.GetBytes('wget-file-content')
            $resp.ContentType = 'text/plain'
            $resp.ContentLength64 = $bytes.Length
            $resp.OutputStream.Write($bytes, 0, $bytes.Length)
            $resp.OutputStream.Close()
        }
    }

    $script:runspace = [runspacefactory]::CreateRunspace()
    $script:runspace.Open()
    $script:ps = [powershell]::Create()
    $script:ps.Runspace = $script:runspace
    [void]$script:ps.AddScript($serverScript).AddArgument($script:listener).AddArgument($script:state)
    [void]$script:ps.BeginInvoke()
}

AfterAll {
    $script:listener.Stop()
    $script:ps.Stop()
    $script:runspace.Close()
}

Describe 'wget' {
    It 'saves body to file by default (filename from URI), no output' {
        Set-Location $TestDrive
        $result = wget "http://127.0.0.1:$script:port/file.txt"
        $result | Should -Be $null
        Get-Content -Raw (Join-Path $TestDrive 'file.txt') | Should -Be 'wget-file-content'
    }

    It '-O saves to given file' {
        $file = Join-Path $TestDrive 'custom.bin'
        wget -O $file "http://127.0.0.1:$script:port/anything"
        Get-Content -Raw $file | Should -Be 'wget-file-content'
    }

    It '-P saves into directory' {
        $dir = Join-Path $TestDrive 'downloads'
        New-Item -ItemType Directory -Path $dir | Out-Null
        wget -P $dir "http://127.0.0.1:$script:port/file.txt"
        Get-Content -Raw (Join-Path $dir 'file.txt') | Should -Be 'wget-file-content'
    }

    It 'warns on -r (recursive not supported)' {
        $warnings = @()
        wget -r "http://127.0.0.1:$script:port/file.txt" -O (Join-Path $TestDrive 'r.txt') -WarningVariable warnings 3>$null
        ($warnings -join ' ') | Should -Match 'recursive'
    }

    It 'warns on -c (continue not supported)' {
        $warnings = @()
        wget -c "http://127.0.0.1:$script:port/file.txt" -O (Join-Path $TestDrive 'c.txt') -WarningVariable warnings 3>$null
        ($warnings -join ' ') | Should -Match 'continue'
    }

    It '-q suppresses error output on failure' {
        $errs = @()
        wget -q "http://127.0.0.1:$script:port/bogus" -ErrorVariable errs -ErrorAction SilentlyContinue
        $errs.Count | Should -Be 0
    }

    It 'reports error on failure without -q' {
        { wget "http://127.0.0.1:1/bogus" -ErrorAction Stop } | Should -Throw
    }

    It 'creates missing parent directories for -O path' {
        $file = Join-Path $TestDrive 'a/b/deep.txt'
        wget -O $file "http://127.0.0.1:$script:port/anything"
        Get-Content -Raw $file | Should -Be 'wget-file-content'
    }
}
