BeforeAll {
    . "$PSScriptRoot/../../src/commands/curl.ps1"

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
            $body = ''
            if ($req.HasEntityBody) {
                $reader = [System.IO.StreamReader]::new($req.InputStream)
                $body = $reader.ReadToEnd()
                $reader.Close()
            }
            $state['last'] = @{
                Method  = $req.HttpMethod
                Body    = $body
                Headers = $req.Headers
                Path    = $req.Url.AbsolutePath
            }
            $resp = $ctx.Response
            $bytes = [System.Text.Encoding]::UTF8.GetBytes('hello-curl-body')
            $resp.ContentType = 'text/plain'
            if ($req.Url.AbsolutePath -eq '/missing') {
                $resp.StatusCode = 404
                $bytes = [System.Text.Encoding]::UTF8.GetBytes('not found')
            }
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

Describe 'curl' {
    It 'fetches body to pipeline' {
        $result = curl "http://127.0.0.1:$script:port/data"
        $result | Should -Be 'hello-curl-body'
    }

    It '-o writes file with body content' {
        $file = Join-Path $TestDrive 'out.txt'
        curl -o $file "http://127.0.0.1:$script:port/data"
        Get-Content -Raw $file | Should -Be 'hello-curl-body'
    }

    It '-I returns headers only' {
        $result = curl -I "http://127.0.0.1:$script:port/data"
        ($result -join "`n") | Should -Match 'Content-Type: text/plain'
        ($result -join "`n") | Should -Not -Match 'hello-curl-body'
    }

    It '-X POST with -d reaches listener as POST with body' {
        curl -X POST -d 'a=1&b=2' "http://127.0.0.1:$script:port/echo" | Out-Null
        $script:state['last'].Method | Should -Be 'POST'
        $script:state['last'].Body | Should -Be 'a=1&b=2'
    }

    It 'custom -H header arrives at listener' {
        curl -H 'X-Custom: foobar' "http://127.0.0.1:$script:port/echo" | Out-Null
        $script:state['last'].Headers['X-Custom'] | Should -Be 'foobar'
    }

    It '-u sends Authorization basic header' {
        curl -u 'user:pass' "http://127.0.0.1:$script:port/echo" | Out-Null
        $auth = $script:state['last'].Headers['Authorization']
        $auth | Should -Match '^Basic '
        $decoded = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($auth -split ' ')[1]))
        $decoded | Should -Be 'user:pass'
    }

    It '-s suppresses error output on 404' {
        $errCount = 0
        curl -s "http://127.0.0.1:$script:port/missing" -ErrorVariable errs 2>$null
        $errs.Count | Should -Be 0
    }

    It 'reports error on 404 without -s' {
        { curl "http://127.0.0.1:$script:port/missing" -ErrorAction Stop } | Should -Throw
    }
}
