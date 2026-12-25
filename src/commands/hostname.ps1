function hostname {
    <#
    .SYNOPSIS
        Linux-style hostname for PowerShell.
    .DESCRIPTION
        Prints the machine's host name. By default (or with -s) prints the
        short host name. -f prints the fully qualified domain name, -d prints
        only the domain name, and -F reads the host name from a file.
        Takes no positional arguments; pipeline input is accepted and ignored.
    .EXAMPLE
        hostname
    .EXAMPLE
        hostname -f
    .EXAMPLE
        hostname -d
    .EXAMPLE
        hostname -F /etc/hostname
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        [string]$InputObject,

        # -f and -F differ only by case, and PowerShell parameter binding is
        # case-insensitive, so they cannot both be aliases (nor can either
        # parameter name start with F, or -f/-F would bind to it). Short
        # flags are therefore parsed case-sensitively from $Remaining below.
        [switch]$QualifiedDomainName,

        [Alias('s')]
        [switch]$Short,

        [Alias('d')]
        [switch]$Domain,

        [string]$HostFile,

        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Remaining
    )

    end {
        $useFullyQualified = $QualifiedDomainName
        $useDomain = $Domain
        $fileValue = $HostFile
        $hasFile = $PSBoundParameters.ContainsKey('HostFile')

        $remainingList = @($Remaining | Where-Object { $null -ne $_ })
        for ($i = 0; $i -lt $remainingList.Count; $i++) {
            $token = $remainingList[$i]
            if ($token -match '^-[a-zA-Z]+$' -and ($token.Substring(1).ToCharArray() | Where-Object { $_ -notin @('f', 'F', 's', 'd') }).Count -eq 0) {
                foreach ($ch in $token.Substring(1).ToCharArray()) {
                    switch ($ch) {
                        'f' { $useFullyQualified = $true }
                        'F' {
                            if ($i + 1 -lt $remainingList.Count) {
                                $fileValue = $remainingList[$i + 1]
                                $hasFile = $true
                                $i++
                            }
                        }
                        'd' { $useDomain = $true }
                        # 's' is the default; nothing to do.
                    }
                }
            }
        }

        if ($hasFile) {
            if (-not (Test-Path -LiteralPath $fileValue -PathType Leaf)) {
                Write-Error "hostname: ${fileValue}: No such file or directory"
                $global:LASTEXITCODE = 1
                return
            }
            $content = Get-Content -LiteralPath $fileValue -Raw -ErrorAction Stop
            $firstLine = @($content -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | Select-Object -First 1)
            if ($firstLine.Count -gt 0) {
                Write-Output $firstLine[0].Trim()
            }
            return
        }

        $shortName = [System.Environment]::MachineName
        if ([string]::IsNullOrWhiteSpace($shortName)) {
            $shortName = $env:COMPUTERNAME
        }
        if ([string]::IsNullOrWhiteSpace($shortName)) {
            try {
                $shortName = ([System.Net.Dns]::GetHostName() -split '\.')[0]
            } catch {
                $shortName = ''
            }
        }

        $fqdn = $shortName
        try {
            $entry = [System.Net.Dns]::GetHostEntry([System.Net.Dns]::GetHostName())
            if ($entry -and $entry.HostName) {
                $fqdn = $entry.HostName
            }
        } catch {
            # DNS lookup unavailable; fall back to short name / domain env below.
        }
        if ($fqdn -notmatch '\.') {
            $dnsDomain = $env:USERDNSDOMAIN
            if (-not [string]::IsNullOrWhiteSpace($dnsDomain)) {
                $fqdn = "$shortName.$($dnsDomain.TrimStart('.'))"
            }
        }

        if ($useDomain) {
            $domainPart = ''
            if ($fqdn -match '\.') {
                $domainPart = ($fqdn -split '\.', 2)[1]
            }
            if ([string]::IsNullOrWhiteSpace($domainPart) -and -not [string]::IsNullOrWhiteSpace($env:USERDNSDOMAIN)) {
                $domainPart = $env:USERDNSDOMAIN.TrimStart('.')
            }
            Write-Output $domainPart
            return
        }

        if ($useFullyQualified) {
            Write-Output $fqdn
            return
        }

        # Default and -s: short name.
        Write-Output $shortName
    }
}
