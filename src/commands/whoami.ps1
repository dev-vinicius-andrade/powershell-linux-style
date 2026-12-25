function whoami {
    <#
    .SYNOPSIS
        Linux-style whoami for PowerShell.
    .DESCRIPTION
        Prints the current user name by default. On Windows the domain
        prefix (e.g. "DOMAIN\user") is stripped. On Linux/macOS the
        username comes from $env:USER, falling back to
        [System.Environment]::UserName.

        -s prints the current user's SID. On Windows this is
        [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value.
        Linux/macOS have no SID, so a synthetic SID built from the numeric
        UID ("S-1-5-0-<uid>") is printed instead.

        -u prints the numeric UID. On Linux/macOS this is $env:UID
        (falling back to `id -u`, then /etc/passwd). On Windows there is
        no numeric UID, so the SID value from
        [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        is printed instead.

        Pipeline input is accepted and ignored; the result is printed
        once, like the native whoami.
    .EXAMPLE
        whoami
    .EXAMPLE
        whoami -s
    .EXAMPLE
        whoami -u
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        $InputObject,

        [Alias('s')]
        [switch]$ShowSid,

        [Alias('u')]
        [switch]$ShowUid
    )

    begin {
        # Resolve identity once, in begin, so piped input does not
        # cause repeated output.
        $username = $null
        $uid = $null
        $sid = $null

        $isWin = $false
        if ($null -ne $IsWindows) { $isWin = $IsWindows }

        if ($isWin) {
            $username = $env:USERNAME
            if (-not $username) {
                try {
                    $username = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
                } catch {
                    $username = $null
                }
            }
            if (-not $username) {
                $username = [System.Environment]::UserName
            }
            # Strip domain prefix: "DOMAIN\user" -> "user", "user@domain" -> "user"
            if ($username -and $username.Contains('\')) {
                $username = $username.Substring($username.LastIndexOf('\') + 1)
            }
            if ($username -and $username.Contains('@')) {
                $username = $username.Substring(0, $username.IndexOf('@'))
            }

            try {
                $sid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            } catch {
                $sid = $null
            }
            $uid = $sid
        } else {
            $username = $env:USER
            if (-not $username) {
                $username = [System.Environment]::UserName
            }

            if ($env:UID -match '^\d+$') {
                $uid = $env:UID
            } else {
                try {
                    $idOutput = & id -u 2>$null
                    if ($idOutput -match '^\d+$') {
                        $uid = [string]$idOutput
                    }
                } catch {
                    $uid = $null
                }
            }
            if (-not $uid -and $username -and (Test-Path -LiteralPath '/etc/passwd')) {
                foreach ($line in (Get-Content -LiteralPath '/etc/passwd' -ErrorAction SilentlyContinue)) {
                    $parts = $line -split ':'
                    if ($parts.Count -ge 3 -and $parts[0] -eq $username -and $parts[2] -match '^\d+$') {
                        $uid = $parts[2]
                        break
                    }
                }
            }

            if ($uid -match '^\d+$') {
                # Linux/macOS have no SID; synthesize one from the UID.
                $sid = "S-1-5-0-$uid"
            }
        }
    }

    process {
        # Input is intentionally ignored (whoami takes no arguments).
    }

    end {
        if ($ShowSid) {
            if ($sid) { $sid; return }
            if ($uid) { "S-1-5-0-$uid"; return }
            if ($username) { $username; return }
            return
        }

        if ($ShowUid) {
            if ($uid) { $uid; return }
            if ($username) { $username; return }
            return
        }

        if ($username) { $username }
    }
}
