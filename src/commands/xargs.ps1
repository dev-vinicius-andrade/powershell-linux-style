function xargs {
    <#
    .SYNOPSIS
        Linux-style xargs for PowerShell.
    .DESCRIPTION
        Reads items from pipeline input (the PowerShell equivalent of stdin),
        builds command invocations from a command template, and runs them.
        The template defaults to 'echo'. Input items are appended to the
        template unless -I is given, in which case each item replaces every
        occurrence of the replacement string in the template and one
        invocation is made per item.

        By default input is split on whitespace, honouring single/double
        quotes and backslash escapes. Use -0 for null-delimited input or
        -d to split on a custom delimiter instead.

        Pipeline input is collected first; if no pipeline input arrives,
        raw stdin is read (when redirected) and tokenised the same way.

        No param() block is used on purpose: $args is parsed in order, so
        attached values (-I{}, -n2, -d,) and bundled switches (-tp) bind
        exactly as GNU xargs expects, and template arguments after the
        command name are always literal.
    .PARAMETER MaxArgs
        Maximum number of input items appended per invocation. Alias: -n
    .PARAMETER ReplaceString
        Replace every occurrence of this string in the template with the
        current input item; one invocation per item. Alias: -I
    .PARAMETER NullDelimited
        Input items are terminated by NUL instead of whitespace. Alias: -0
    .PARAMETER Delimiter
        Split input on this delimiter instead of whitespace. Alias: -d
    .PARAMETER Prompt
        Prompt before each invocation. Not supported (warns and runs
        non-interactively). Alias: -p
    .PARAMETER Trace
        Echo each command line to stderr before running it. Alias: -t
    .EXAMPLE
        'a', 'b' | xargs echo
    .EXAMPLE
        'a b c' | xargs -n 1 echo
    .EXAMPLE
        'a', 'b' | xargs -I{} echo 'item: {}'
    .EXAMPLE
        'a', 'b' | xargs -t echo
    #>
    begin {
        $maxArgs = 0
        $replaceString = $null
        $nullDelimited = $false
        $delimiter = $null
        $prompt = $false
        $trace = $false
        $parseError = $null

        # Parse leading flag tokens from $args. Parsing stops at the first
        # non-flag token (the command template) or at '--'.
        $i = 0
        while ($i -lt $args.Count) {
            $token = [string]$args[$i]
            if ($token -eq '--') { $i++; break }
            if ($token.Length -lt 2 -or $token[0] -ne '-') { break }
            if ($token -eq '-') { break }

            $body = $token.Substring(1)
            $consumedNext = $false
            $unknownFlag = $false
            $j = 0
            while ($j -lt $body.Length) {
                $ch = $body[$j]
                switch -CaseSensitive ($ch) {
                    '0' { $nullDelimited = $true; $j++ }
                    'p' { $prompt = $true; $j++ }
                    't' { $trace = $true; $j++ }
                    { $_ -in @('n', 'I', 'd') } {
                        $value = $null
                        if ($j + 1 -lt $body.Length) {
                            $value = $body.Substring($j + 1)
                            if ($value.StartsWith('=')) { $value = $value.Substring(1) }
                        } elseif ($i + 1 -lt $args.Count) {
                            $value = [string]$args[$i + 1]
                            $consumedNext = $true
                        }
                        if ($null -eq $value) {
                            $parseError = "xargs: option -$ch requires an argument"
                        } else {
                            if ($ch -eq 'I' -and $value -eq '') {
                                # PowerShell parses -I{} as -I plus an empty
                                # string ({} is an empty scriptblock); the
                                # intended replacement string is '{}'.
                                $value = '{}'
                            }
                            if ($ch -eq 'n') {
                                if ($value -match '^-?\d+$') { $maxArgs = [int]$value }
                                else { $parseError = "xargs: invalid number of arguments: $value" }
                            } elseif ($ch -eq 'I') {
                                $replaceString = $value
                            } else {
                                $delimiter = $value
                            }
                        }
                        $j = $body.Length
                    }
                    default {
                        # Unknown flag: treat the whole token as template start.
                        $unknownFlag = $true
                        $j = $body.Length
                    }
                }
            }
            if ($unknownFlag) { break }
            $i++
            if ($consumedNext) { $i++ }
            if ($parseError) { break }
        }
        $template = @()
        while ($i -lt $args.Count) {
            $template += [string]$args[$i]
            $i++
        }
        if ($template.Count -eq 0) { $template = @('echo') }

        $pipelineItems = [System.Collections.Generic.List[string]]::new()

        # Split one raw input string into items according to -0 / -d / default.
        function ConvertTo-XargsItems {
            param([string]$Text)

            if ($null -eq $Text) { return @() }

            if ($nullDelimited) {
                return @($Text -split "`0" | Where-Object { $_ -ne '' })
            }

            if ($delimiter) {
                $delim = $delimiter
                # Interpret common escape sequences in the delimiter itself.
                if ($delim.Length -eq 2 -and $delim[0] -eq '\') {
                    $delim = switch ($delim[1]) {
                        'n' { "`n" }
                        't' { "`t" }
                        'r' { "`r" }
                        '0' { "`0" }
                        '\' { '\' }
                        default { $delim }
                    }
                }
                return @($Text -split [regex]::Escape($delim) | Where-Object { $_ -ne '' })
            }

            # Default: whitespace split honouring quotes and backslash escapes.
            $tokens = [System.Collections.Generic.List[string]]::new()
            $current = [System.Text.StringBuilder]::new()
            $inSingle = $false
            $inDouble = $false
            $hasToken = $false
            $chars = $Text.ToCharArray()
            for ($k = 0; $k -lt $chars.Length; $k++) {
                $ch = $chars[$k]
                if ($inSingle) {
                    if ($ch -eq "'") { $inSingle = $false }
                    else { [void]$current.Append($ch) }
                    $hasToken = $true
                    continue
                }
                if ($inDouble) {
                    if ($ch -eq '"') { $inDouble = $false }
                    elseif ($ch -eq '\' -and $k + 1 -lt $chars.Length) { $k++; [void]$current.Append($chars[$k]) }
                    else { [void]$current.Append($ch) }
                    $hasToken = $true
                    continue
                }
                switch ($ch) {
                    { $_ -in @(' ', "`t", "`r", "`n") } {
                        if ($hasToken) {
                            $tokens.Add($current.ToString())
                            [void]$current.Clear()
                            $hasToken = $false
                        }
                    }
                    "'" { $inSingle = $true; $hasToken = $true }
                    '"' { $inDouble = $true; $hasToken = $true }
                    '\' {
                        if ($k + 1 -lt $chars.Length) { $k++; [void]$current.Append($chars[$k]) }
                        $hasToken = $true
                    }
                    default { [void]$current.Append($ch); $hasToken = $true }
                }
            }
            if ($hasToken) { $tokens.Add($current.ToString()) }
            return $tokens.ToArray()
        }

        # Quote one argument for Invoke-Expression.
        function ConvertTo-XargsQuoted {
            param([string]$Arg)
            if ($null -eq $Arg -or $Arg -eq '') { return "''" }
            if ($Arg -match '^[A-Za-z0-9_./:+\-=]+$') { return $Arg }
            return "'" + ($Arg -replace "'", "''") + "'"
        }
    }

    process {
        if ($null -ne $_) {
            $pipelineItems.Add([string]$_)
        }
    }

    end {
        if ($parseError) {
            Write-Error $parseError
            return
        }
        if ($maxArgs -lt 0) {
            Write-Error "xargs: invalid number of arguments: $maxArgs"
            return
        }
        if ($prompt) {
            Write-Warning 'xargs: -p (prompt) is not supported; running non-interactively'
        }

        # Collect items: pipeline first, else raw stdin when redirected.
        $items = [System.Collections.Generic.List[string]]::new()
        if ($pipelineItems.Count -gt 0) {
            foreach ($raw in $pipelineItems) {
                foreach ($tok in (ConvertTo-XargsItems -Text $raw)) {
                    $items.Add($tok)
                }
            }
        } elseif ([Console]::IsInputRedirected) {
            $rawStdin = [Console]::In.ReadToEnd()
            if ($rawStdin) {
                foreach ($tok in (ConvertTo-XargsItems -Text $rawStdin)) {
                    $items.Add($tok)
                }
            }
        }

        # Build invocation argument lists.
        $invocations = [System.Collections.Generic.List[object[]]]::new()
        if ($replaceString) {
            $hasRepl = @($template | Where-Object { $_ -like "*$replaceString*" }).Count -gt 0
            foreach ($item in $items) {
                $argv = [System.Collections.Generic.List[string]]::new()
                foreach ($part in $template) {
                    if ($hasRepl) {
                        $argv.Add($part.Replace($replaceString, $item))
                    } else {
                        $argv.Add($part)
                    }
                }
                if (-not $hasRepl) { $argv.Add($item) }
                $invocations.Add($argv.ToArray())
            }
            if ($invocations.Count -eq 0) {
                # GNU xargs with -I and empty input runs nothing.
                return
            }
        } else {
            $chunkSize = if ($maxArgs -gt 0) { $maxArgs } else { [int]::MaxValue }
            if ($items.Count -eq 0) {
                $invocations.Add($template)
            } else {
                for ($start = 0; $start -lt $items.Count; $start += $chunkSize) {
                    $end = [Math]::Min($start + $chunkSize, $items.Count)
                    $argv = [System.Collections.Generic.List[string]]::new()
                    foreach ($part in $template) { $argv.Add($part) }
                    for ($k = $start; $k -lt $end; $k++) { $argv.Add($items[$k]) }
                    $invocations.Add($argv.ToArray())
                }
            }
        }

        foreach ($argv in $invocations) {
            if ($trace) {
                $display = ($argv | ForEach-Object { ConvertTo-XargsQuoted -Arg $_ }) -join ' '
                Write-Error $display
            }
            $line = ($argv | ForEach-Object { ConvertTo-XargsQuoted -Arg $_ }) -join ' '
            Invoke-Expression $line
        }
    }
}
