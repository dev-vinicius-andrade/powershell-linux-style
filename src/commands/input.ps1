function input {
    <#
    .SYNOPSIS
        Linux-style input redirection helper for PowerShell.
    .DESCRIPTION
        Reads one or more files and outputs their lines to the pipeline,
        so `input file.txt | grep foo` behaves like `grep foo < file.txt`.
        Pipeline input is accepted but ignored; output is produced once,
        in the end block. By default each line is output as a string.
        -n numbers lines like `cat -n`, -r outputs each whole file as a
        single string, and -e shows line endings like `cat -E` (a trailing
        $ on each line). Missing files write an error and processing
        continues with the remaining files.
    .EXAMPLE
        input file.txt | grep foo
    .EXAMPLE
        input -n file.txt
    .EXAMPLE
        input -r file.txt
    .EXAMPLE
        input -e file.txt
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('n')]
        [switch]$Number,

        [Alias('r')]
        [switch]$Raw,

        [Alias('e')]
        [switch]$ShowEnds
    )

    begin {
        # Pipeline input is intentionally ignored: collect nothing, output
        # once in end. The process block exists only to consume the pipeline.
    }

    process {
        # Consume pipeline input without using it.
    }

    end {
        if (-not $Path -or $Path.Count -eq 0) {
            return
        }

        $lineNum = 0
        foreach ($filePath in $Path) {
            if (-not (Test-Path -LiteralPath $filePath)) {
                Write-Error "input: cannot open '$filePath' for reading: No such file or directory"
                continue
            }
            if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
                Write-Error "input: cannot open '$filePath' for reading: Is a directory"
                continue
            }

            if ($Raw) {
                # Whole file as one string. -r takes precedence over -n.
                $content = [System.IO.File]::ReadAllText($filePath)
                if ($ShowEnds) { $content = $content + '$' }
                Write-Output $content
                continue
            }

            $content = Get-Content -LiteralPath $filePath -ErrorAction SilentlyContinue
            if ($null -eq $content) { continue }

            foreach ($line in $content) {
                $lineNum++
                $formatted = [string]$line
                if ($ShowEnds) { $formatted = $formatted + '$' }
                if ($Number) {
                    $formatted = [string]::Format("{0,6}`t{1}", $lineNum, $formatted)
                }
                Write-Output $formatted
            }
        }
    }
}
