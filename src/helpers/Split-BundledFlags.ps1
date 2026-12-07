function Split-BundledFlags {
    <#
    .SYNOPSIS
        Expands bundled short flags (-la) into separate flags (-l -a).
    .DESCRIPTION
        GNU tools accept bundled single-char flags. PowerShell parameter binding
        does not, so each public command wrapper runs its argument list through
        this helper first. A token like -la is split only when every character
        after the dash is a known single-character alias of that command, so
        multi-character aliases like ls -rev or tar -ChangeDir are never touched.
    #>
    param(
        [string]$Command,
        [object[]]$ArgsList
    )

    if (-not $ArgsList -or $ArgsList.Count -eq 0) { return $ArgsList }

    $cmd = Get-Command "impl_$Command" -ErrorAction SilentlyContinue
    if (-not $cmd) { return $ArgsList }

    # Collect the command's single-character parameter aliases (case-insensitive)
    $aliasChars = @{}
    foreach ($p in $cmd.Parameters.Values) {
        foreach ($a in $p.Aliases) {
            if ($a.Length -eq 1) { $aliasChars[$a.ToUpperInvariant()] = $true }
        }
    }

    $out = [System.Collections.Generic.List[object]]::new()
    foreach ($t in $ArgsList) {
        if ($t -is [string] -and $t -match '^-[a-zA-Z]{2,}$') {
            $chars = $t.Substring(1).ToUpperInvariant().ToCharArray()
            $allKnown = $true
            foreach ($c in $chars) {
                if (-not $aliasChars.ContainsKey([string]$c)) { $allKnown = $false; break }
            }
            if ($allKnown) {
                foreach ($c in $t.Substring(1).ToCharArray()) { $out.Add("-$c") }
            } else {
                $out.Add($t)
            }
        } else {
            $out.Add($t)
        }
    }
    return $out.ToArray()
}
