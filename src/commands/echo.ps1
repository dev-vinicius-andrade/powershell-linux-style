function echo {
    <#
    .SYNOPSIS
        Linux-style echo for PowerShell.
    .DESCRIPTION
        Prints arguments joined by single spaces, followed by a newline.
        With no arguments, prints an empty line. Pipeline input is printed
        as-is, one item per line.

        No param() block is used on purpose: any [Parameter] attribute
        makes this an advanced function, whose common parameters make -e
        ambiguous (-ErrorAction/-ErrorVariable) and -E collide. Instead,
        $args is parsed in order, so -e (interpret escapes) and -E (no
        escape interpretation) stay case-sensitive. Only leading flag
        tokens are treated as flags; once the first operand is seen,
        remaining tokens are printed literally. Bundled flags such as
        -ne work.
    .EXAMPLE
        echo hello world
    .EXAMPLE
        echo -n hello
    .EXAMPLE
        echo -e "a\tb"
    .EXAMPLE
        echo -E 'a\nb'
    .EXAMPLE
        "one" | echo
    #>
    begin {
        # Parse leading flag tokens from $args. Bundled flags (-ne) are
        # expanded character by character; 'e' and 'E' are case-sensitive.
        # Parsing stops at the first non-flag token or '--'.
        $noNewline = $false
        $interpretEscapes = $false
        $operands = [System.Collections.Generic.List[string]]::new()

        $i = 0
        while ($i -lt $args.Count) {
            $token = [string]$args[$i]
            if ($token -eq '--') {
                $i++
                break
            }
            if ($token -match '^-[a-zA-Z]+$' -and $token.Length -ge 2) {
                $allKnown = $true
                foreach ($ch in $token.Substring(1).ToCharArray()) {
                    if ($ch -notin @('n', 'e', 'E')) { $allKnown = $false; break }
                }
                if ($allKnown) {
                    foreach ($ch in $token.Substring(1).ToCharArray()) {
                        switch -CaseSensitive ($ch) {
                            'n' { $noNewline = $true }
                            'e' { $interpretEscapes = $true }
                            'E' { $interpretEscapes = $false }
                        }
                    }
                    $i++
                    continue
                }
            }
            break
        }
        while ($i -lt $args.Count) {
            $operands.Add([string]$args[$i])
            $i++
        }

        $pipelineItems = [System.Collections.Generic.List[string]]::new()

        # Interpret backslash escapes: \n, \t, \r, \\, \a, \b, \f, \v,
        # and \c (stop output, suppress trailing newline). Unknown
        # escapes are left as-is (backslash preserved).
        function Convert-EchoEscapes {
            param([string]$Text, [ref]$SuppressNewline)

            $sb = [System.Text.StringBuilder]::new()
            $chars = $Text.ToCharArray()
            for ($j = 0; $j -lt $chars.Length; $j++) {
                if ($chars[$j] -eq '\' -and $j + 1 -lt $chars.Length) {
                    $next = $chars[$j + 1]
                    switch -CaseSensitive ($next) {
                        'n' { [void]$sb.Append("`n"); $j++ }
                        't' { [void]$sb.Append("`t"); $j++ }
                        'r' { [void]$sb.Append("`r"); $j++ }
                        '\' { [void]$sb.Append('\'); $j++ }
                        'a' { [void]$sb.Append([char]7); $j++ }
                        'b' { [void]$sb.Append("`b"); $j++ }
                        'f' { [void]$sb.Append("`f"); $j++ }
                        'v' { [void]$sb.Append([char]11); $j++ }
                        'c' { $SuppressNewline.Value = $true; return $sb.ToString() }
                        default {
                            [void]$sb.Append('\')
                            [void]$sb.Append($next)
                            $j++
                        }
                    }
                } else {
                    [void]$sb.Append($chars[$j])
                }
            }
            return $sb.ToString()
        }
    }

    process {
        if ($null -ne $_) {
            $pipelineItems.Add([string]$_)
        }
    }

    end {
        # Pipeline input: each item printed as-is, one per line.
        if ($pipelineItems.Count -gt 0) {
            foreach ($item in $pipelineItems) {
                $item
            }
            if ($operands.Count -eq 0) { return }
        }

        $text = $operands -join ' '
        $suppressNewline = $false
        if ($interpretEscapes) {
            $text = Convert-EchoEscapes -Text $text -SuppressNewline ([ref]$suppressNewline)
        }

        if ($noNewline -or $suppressNewline) {
            [Console]::Out.Write($text)
        } else {
            $text
        }
    }
}

# Aliases take precedence over functions, so the built-in `echo` alias
# (Write-Output) would shadow this function. Remove it once defined.
Remove-Item -Path 'Alias:echo' -Force -ErrorAction SilentlyContinue
