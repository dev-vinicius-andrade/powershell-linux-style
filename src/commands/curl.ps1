function curl {
    <#
    .SYNOPSIS
        Linux-style curl for PowerShell.
    .DESCRIPTION
        Wraps Invoke-WebRequest with GNU curl flag names. By default the
        response body is written to the pipeline as a string, like curl
        prints the body. Invoke-WebRequest follows redirects by default
        (up to MaximumRedirection, default 5), which matches curl's -L
        behavior; -L is accepted for compatibility and documented.

        Note on -O: PowerShell parameter aliases are case-insensitive, so
        -o and -O cannot both be declared. -o writes to a named file; the
        remote-name save is available as -RemoteName (the -O shorthand is
        reserved by the -o alias and cannot be bound separately).
    .EXAMPLE
        curl https://example.com
    .EXAMPLE
        curl -o out.json https://example.com/api
    .EXAMPLE
        curl -X POST -d 'a=1' -H 'Content-Type: application/x-www-form-urlencoded' https://example.com
    .EXAMPLE
        curl -u user:pass https://example.com
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Uri,

        [Alias('o')]
        [string]$OutputFile,

        [switch]$RemoteName,

        [Alias('L')]
        [switch]$Location,

        [Alias('s')]
        [switch]$Silent,

        [Alias('I')]
        [switch]$Head,

        [Alias('X')]
        [string]$RequestMethod,

        [Alias('H')]
        [string[]]$Headers,

        [Alias('d')]
        [string]$Data,

        [Alias('u')]
        [string]$User
    )

    $iwrParams = @{
        Uri                     = $Uri
        MaximumRedirection      = 5
        SkipHttpErrorCheck      = $true
        ErrorAction             = 'Stop'
    }

    # Method
    if ($Head) {
        $iwrParams['Method'] = 'Head'
    } elseif ($RequestMethod) {
        $iwrParams['Method'] = $RequestMethod
    } elseif ($Data) {
        # -d implies POST unless -X given
        $iwrParams['Method'] = 'Post'
    }

    # Body
    if ($Data) { $iwrParams['Body'] = $Data }

    # Headers: translate "Name: value" strings
    if ($Headers) {
        $headerHash = @{}
        foreach ($h in $Headers) {
            $idx = $h.IndexOf(':')
            if ($idx -gt 0) {
                $name = $h.Substring(0, $idx).Trim()
                $value = $h.Substring($idx + 1).Trim()
                $headerHash[$name] = $value
            } else {
                Write-Error "curl: invalid header format '$h' (expected 'Name: value')"
                return
            }
        }
        $iwrParams['Headers'] = $headerHash
    }

    # Basic auth: build the Authorization header directly, mirroring
    # curl's default Basic scheme (avoids Credential's plaintext-over-http block)
    if ($User) {
        $pair = $User.Split(':', 2)
        $userName = $pair[0]
        $password = if ($pair.Length -gt 1) { $pair[1] } else { '' }
        $token = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($User))
        if (-not $iwrParams['Headers']) { $iwrParams['Headers'] = @{} }
        $iwrParams['Headers']['Authorization'] = "Basic $token"
    }

    try {
        $response = Invoke-WebRequest @iwrParams
    } catch {
        if (-not $Silent) {
            Write-Error "curl: $(($_.Exception.Message))"
        }
        return
    }

    # With SkipHttpErrorCheck, HTTP errors come back as responses; map them to
    # errors ourselves like curl's failure exit
    if ($response.StatusCode -ge 400) {
        if (-not $Silent) {
            Write-Error "curl: ($($response.StatusCode)) response status does not indicate success"
        }
        return
    }

    if ($Head) {
        # curl -I prints headers only
        foreach ($key in $response.Headers.Keys) {
            '{0}: {1}' -f $key, ($response.Headers[$key] -join ', ')
        }
        return
    }

    $body = $response.Content
    if ($body -is [byte[]]) {
        $body = [System.Text.Encoding]::UTF8.GetString($body)
    }
    $body = [string]$body

    if ($OutputFile) {
        Set-Content -LiteralPath $OutputFile -Value $body -NoNewline -Encoding UTF8
    } elseif ($RemoteName) {
        $fileName = ([uri]$Uri).Segments[-1]
        if (-not $fileName) { $fileName = 'index.html' }
        Set-Content -LiteralPath $fileName -Value $body -NoNewline -Encoding UTF8
    } else {
        # curl prints the body
        $body
    }
}
