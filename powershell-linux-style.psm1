# Dot-source helpers first (commands may depend on them)
Get-ChildItem -Path "$PSScriptRoot/src/helpers/*.ps1" -ErrorAction SilentlyContinue |
    ForEach-Object { . $_.FullName }

# Dot-source each command file
Get-ChildItem -Path "$PSScriptRoot/src/commands/*.ps1" -ErrorAction SilentlyContinue |
    ForEach-Object { . $_.FullName }

# Wrap every public command so GNU bundled short flags work: `ls -la` binds as
# `ls -l -a`. The original function is preserved as impl_<name>; the wrapper
# expands bundled tokens via Split-BundledFlags, then re-invokes the command
# through Invoke-Expression in the wrapper's own scope (so impl_*, the helper
# and $pi are all visible). Array splatting cannot be used: it binds every
# token positionally and never parses -switch tokens. Flag-shaped tokens stay
# bare so the parser binds them as parameters; value tokens are single-quoted.
# Pipeline input is collected once into $pi and piped explicitly, so the
# $input enumerator is never consumed twice.
Get-ChildItem -Path "$PSScriptRoot/src/commands/*.ps1" -ErrorAction SilentlyContinue |
    ForEach-Object {
        $_name = $_.BaseName
        if (-not (Get-Command $_name -ErrorAction SilentlyContinue)) { return }

        Set-Item -Path "function:script:impl_$_name" -Value (Get-Command $_name).Definition

        $_wrapperBody = @"
    `$pi = @(`$input)
    `$a = Split-BundledFlags -Command '$_name' -ArgsList @(`$args)
    `$line = (`$a | ForEach-Object {
        if (`$_ -is [System.Array]) { "'" + ((`$_ -join ',') -replace "'", "''") + "'" }
        elseif (`$_ -match '^-[a-zA-Z]') { `$_ }
        else { "'" + (`$_ -replace "'", "''") + "'" }
    }) -join ' '
    if (`$pi.Count -gt 0) {
        Invoke-Expression ('`$pi | impl_$_name ' + `$line)
    } else {
        Invoke-Expression ('impl_$_name ' + `$line)
    }
"@
        Set-Item -Path "function:script:$_name" -Value $_wrapperBody
    }
