function mlc {
    <#
    .SYNOPSIS
        Multi-line command executor for PowerShell.
    .DESCRIPTION
        Collects multi-line text input (from pipeline or interactive stdin) and
        executes each line sequentially as a script block. Stops on an empty line
        or EOF when reading interactively. Output streams to stdout/stderr
        normally. Designed for pasting batches of commands into a terminal.
    .EXAMPLE
        echo "Get-Date`nhostname" | mlc
    .EXAMPLE
        mlc
        # then paste multiple lines; press Enter on an empty line to execute
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        [string]$InputObject
    )

    begin {
        $script:lines = [System.Collections.Generic.List[string]]::new()
        $script:pipelineUsed = $false
    }

    process {
        if ($null -ne $InputObject) {
            $script:pipelineUsed = $true
            foreach ($line in $InputObject -split "`n") {
                $trimmed = $line.TrimEnd("`r")
                $script:lines.Add($trimmed)
            }
        }
    }

    end {
        # Interactive mode: read from console until empty line or EOF
        if (-not $script:pipelineUsed) {
            try {
                while ($true) {
                    $raw = [Console]::In.ReadLine()
                    if ($null -eq $raw) { break }
                    if ([string]::IsNullOrEmpty($raw)) { break }
                    $script:lines.Add($raw)
                }
            } catch {
                # Non-interactive host without pipeline input — nothing to do
                return
            }
        }

        if ($script:lines.Count -eq 0) { return }

        # Blank lines at the edges are delimiters (e.g. a trailing newline);
        # interior blank lines are preserved as empty output below.
        while ($script:lines.Count -gt 0 -and [string]::IsNullOrWhiteSpace($script:lines[0])) {
            $script:lines.RemoveAt(0)
        }
        while ($script:lines.Count -gt 0 -and [string]::IsNullOrWhiteSpace($script:lines[-1])) {
            $script:lines.RemoveAt($script:lines.Count - 1)
        }
        if ($script:lines.Count -eq 0) { return }

        # Execute collected lines sequentially, one at a time
        foreach ($line in $script:lines) {
            if ([string]::IsNullOrWhiteSpace($line)) {
                Write-Output ''
                continue
            }
            try {
                Invoke-Expression $line
            } catch {
                Write-Error -Message $_.Exception.Message
            }
        }
    }
}