function wc {
    <#
    .SYNOPSIS
        Linux-style wc for PowerShell.
    .DESCRIPTION
        Wraps Measure-Object and string counting with GNU wc flag names.
        Accepts pipeline input (strings or file paths) and outputs formatted
        text matching GNU wc output by default.
    .EXAMPLE
        wc file.txt
    .EXAMPLE
        wc -l file.txt
    .EXAMPLE
        "hello world" | wc -w
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Path,

        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [Alias('l')]
        [switch]$Lines,

        [Alias('w')]
        [switch]$Words,

        [Alias('c')]
        [switch]$Bytes,

        [Alias('m')]
        [switch]$Chars
    )

    begin {
        $script:pipelinePaths = [System.Collections.Generic.List[string]]::new()
        $script:pipelineStrings = [System.Collections.Generic.List[string]]::new()

        # If no specific flag is set, show all counts
        $script:showAll = -not ($Lines -or $Words -or $Bytes -or $Chars)
    }

    process {
        if ($null -ne $InputObject) {
            if ($InputObject -is [System.IO.FileInfo] -or $InputObject -is [System.IO.DirectoryInfo]) {
                $script:pipelinePaths.Add($InputObject.FullName)
            } else {
                $script:pipelineStrings.Add([string]$InputObject)
            }
        }
    }

    end {
        # Helper to format output line
        function Format-WcOutput {
            param(
                [int]$LineCount,
                [int]$WordCount,
                [int]$CharCount,
                [string]$Name
            )

            $parts = [System.Collections.Generic.List[string]]::new()

            if ($Lines -or $script:showAll) {
                $parts.Add('{0,7}' -f $LineCount)
            }
            if ($Words -or $script:showAll) {
                $parts.Add('{0,7}' -f $WordCount)
            }
            if ($Bytes -or $Chars -or $script:showAll) {
                $parts.Add('{0,7}' -f $CharCount)
            }
            if ($Name) {
                $parts.Add($Name)
            }

            return ($parts -join ' ')
        }

        # Merge explicit Path parameter with pipeline paths
        $allPaths = [System.Collections.Generic.List[string]]::new()
        if ($Path) { foreach ($p in $Path) { $allPaths.Add($p) } }
        foreach ($p in $script:pipelinePaths) { $allPaths.Add($p) }

        # Process pipeline string input (no file paths)
        if ($script:pipelineStrings.Count -gt 0 -and $allPaths.Count -eq 0) {
            $allText = $script:pipelineStrings -join "`n"
            # Count newlines for line count (GNU wc counts newline characters)
            $lineCount = ([regex]::Matches($allText, "`n")).Count
            $wordCount = ($allText -split '\s+' | Where-Object { $_ -ne '' }).Count
            $charCount = $allText.Length

            Format-WcOutput -LineCount $lineCount -WordCount $wordCount -CharCount $charCount -Name ''
            return
        }

        # Process file paths
        $totalLines = 0
        $totalWords = 0
        $totalChars = 0
        $fileCount = 0

        foreach ($filePath in $allPaths) {
            if (-not (Test-Path -LiteralPath $filePath)) {
                continue
            }

            $fileCount++

            # For bytes (-c), use file size; for chars (-m) or default, read content
            if ($Bytes -and -not $Chars -and -not $script:showAll) {
                $fileInfo = Get-Item -LiteralPath $filePath
                $charCount = [int]$fileInfo.Length
                # Still need line and word counts if showing all
                $content = Get-Content -LiteralPath $filePath -Raw -ErrorAction SilentlyContinue
                if ($null -eq $content) { $content = '' }
                $lineCount = ([regex]::Matches($content, "`n")).Count
                $wordCount = ($content -split '\s+' | Where-Object { $_ -ne '' }).Count
            } else {
                $content = Get-Content -LiteralPath $filePath -Raw -ErrorAction SilentlyContinue
                if ($null -eq $content) { $content = '' }
                $lineCount = ([regex]::Matches($content, "`n")).Count
                $wordCount = ($content -split '\s+' | Where-Object { $_ -ne '' }).Count
                if ($Bytes) {
                    # Approximate bytes via char count for text files
                    $charCount = $content.Length
                } else {
                    $charCount = $content.Length
                }
            }

            $totalLines += $lineCount
            $totalWords += $wordCount
            $totalChars += $charCount

            Format-WcOutput -LineCount $lineCount -WordCount $wordCount -CharCount $charCount -Name $filePath
        }

        # Show total line when multiple files processed
        if ($fileCount -gt 1) {
            Format-WcOutput -LineCount $totalLines -WordCount $totalWords -CharCount $totalChars -Name 'total'
        }
    }
}