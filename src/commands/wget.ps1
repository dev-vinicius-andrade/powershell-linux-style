function wget {
    <#
    .SYNOPSIS
        Linux-style wget for PowerShell.
    .DESCRIPTION
        Wraps Invoke-WebRequest with GNU wget flag names. Unlike curl, wget
        SAVES the resource to a file by default and outputs nothing on
        success. The file name is taken from the URI's last segment.
        -c (continue) and -r (recursive) are not supported and emit a
        warning before being ignored.
    .EXAMPLE
        wget https://example.com/file.zip
    .EXAMPLE
        wget -O custom-name.txt https://example.com/file.zip
    .EXAMPLE
        wget -P ~/downloads https://example.com/file.zip
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Uri,

        [Alias('O')]
        [string]$OutputFile,

        [Alias('q')]
        [switch]$Quiet,

        [Alias('P')]
        [string]$DirectoryPrefix,

        [Alias('c')]
        [switch]$Continue,

        [Alias('r')]
        [switch]$Recursive
    )

    if ($Continue) {
        Write-Warning "wget: continue (-c) is not supported; downloading from scratch"
    }
    if ($Recursive) {
        Write-Warning "wget: recursive download (-r) is not supported; ignoring"
    }

    try {
        $response = Invoke-WebRequest -Uri $Uri -MaximumRedirection 5 -ErrorAction Stop
    } catch {
        if (-not $Quiet) {
            Write-Error "wget: $($_.Exception.Message)"
        }
        return
    }

    $body = $response.Content
    if ($body -is [byte[]]) {
        $bytes = $body
    } else {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes([string]$body)
    }

    # Determine target path
    if ($OutputFile) {
        $targetPath = $OutputFile
    } else {
        $fileName = ([uri]$Uri).Segments[-1]
        if (-not $fileName) { $fileName = 'index.html' }
        if ($DirectoryPrefix) {
            $targetPath = Join-Path $DirectoryPrefix $fileName
        } else {
            $targetPath = $fileName
        }
    }

    $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($targetPath)
    $parent = Split-Path -Path $resolved -Parent
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -Path $parent -ItemType Directory -Force | Out-Null
    }
    [System.IO.File]::WriteAllBytes($resolved, $bytes)
}
