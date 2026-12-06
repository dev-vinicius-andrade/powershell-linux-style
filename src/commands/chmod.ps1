function chmod {
    <#
    .SYNOPSIS
        Linux-style chmod for PowerShell.
    .DESCRIPTION
        Applies Unix-style permission modes (octal like 755/644 or symbolic like u+x, a+r, go-w, u=rw)
        to files and directories. On Unix platforms it uses (Get-Item).UnixFileMode /
        [System.IO.File]::SetUnixFileMode. On Windows only the read-only attribute is mapped from the
        owner-write bit, with a warning; it never crashes. Silent by default, like GNU chmod.
    .EXAMPLE
        chmod 755 script.sh
    .EXAMPLE
        chmod u+x deploy.sh
    .EXAMPLE
        chmod -R go-w build/
    .EXAMPLE
        chmod --reference ref.txt target.txt
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Mode,

        [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
        [string[]]$Path,

        [Alias('R')]
        [switch]$Recursive,

        [Alias('v')]
        [switch]$VerboseOutput,

        [Alias('c')]
        [switch]$ChangesOnly,

        [Alias('--reference')]
        [string]$Reference
    )

    begin {
        # GNU-style --reference parsing (PowerShell does not support double-dash parameter aliases)
        if ($Mode -like '--reference=*') {
            $Reference = $Mode.Substring('--reference='.Length)
            $Mode = $null
        } elseif ($Mode -eq '--reference') {
            if (-not $Path) {
                $ex = [System.ArgumentException]::new('chmod: option --reference requires an argument')
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'ChmodReferenceNoArg', 'InvalidArgument', $null)
                $PSCmdlet.ThrowTerminatingError($err)
            }
            $Reference = $Path[0]
            $Path = @($Path | Select-Object -Skip 1)
            $Mode = $null
        }

        $isUnix = $PSVersionTable.Platform -eq 'Unix'

        # GNU-style: with --reference the first positional argument is the target path
        if ($Reference -and -not $Path) {
            $Path = @($Mode)
            $Mode = $null
        }

        if (-not $Path) {
            $ex = [System.ArgumentException]::new('chmod: missing operand')
            $err = [System.Management.Automation.ErrorRecord]::new($ex, 'ChmodMissingOperand', 'InvalidArgument', $null)
            $PSCmdlet.ThrowTerminatingError($err)
        }

        function ConvertTo-BitsFromDigits {
            param([string]$Octal)
            $digits = if ($Octal.Length -ge 4) { $Octal.Substring($Octal.Length - 3) } else { $Octal }
            $u = [int][string]$digits[0]
            $g = [int][string]$digits[1]
            $o = [int][string]$digits[2]
            return ($u * 64) + ($g * 8) + $o
        }

        function ConvertTo-DigitsFromBits {
            param([int]$Bits)
            return '{0}{1}{2}' -f (($Bits -shr 6) -band 7), (($Bits -shr 3) -band 7), ($Bits -band 7)
        }

        function ConvertTo-UnixFileMode {
            param([int]$Bits)
            $m = [System.IO.UnixFileMode]::None
            if ($Bits -band 256) { $m = $m -bor [System.IO.UnixFileMode]::UserRead }
            if ($Bits -band 128) { $m = $m -bor [System.IO.UnixFileMode]::UserWrite }
            if ($Bits -band 64)  { $m = $m -bor [System.IO.UnixFileMode]::UserExecute }
            if ($Bits -band 32)  { $m = $m -bor [System.IO.UnixFileMode]::GroupRead }
            if ($Bits -band 16)  { $m = $m -bor [System.IO.UnixFileMode]::GroupWrite }
            if ($Bits -band 8)   { $m = $m -bor [System.IO.UnixFileMode]::GroupExecute }
            if ($Bits -band 4)   { $m = $m -bor [System.IO.UnixFileMode]::OtherRead }
            if ($Bits -band 2)   { $m = $m -bor [System.IO.UnixFileMode]::OtherWrite }
            if ($Bits -band 1)   { $m = $m -bor [System.IO.UnixFileMode]::OtherExecute }
            return $m
        }

        function ConvertFrom-UnixFileMode {
            param([System.IO.UnixFileMode]$Ufm)
            $bits = 0
            if ($Ufm -band [System.IO.UnixFileMode]::UserRead)     { $bits += 256 }
            if ($Ufm -band [System.IO.UnixFileMode]::UserWrite)    { $bits += 128 }
            if ($Ufm -band [System.IO.UnixFileMode]::UserExecute)  { $bits += 64 }
            if ($Ufm -band [System.IO.UnixFileMode]::GroupRead)    { $bits += 32 }
            if ($Ufm -band [System.IO.UnixFileMode]::GroupWrite)   { $bits += 16 }
            if ($Ufm -band [System.IO.UnixFileMode]::GroupExecute) { $bits += 8 }
            if ($Ufm -band [System.IO.UnixFileMode]::OtherRead)    { $bits += 4 }
            if ($Ufm -band [System.IO.UnixFileMode]::OtherWrite)   { $bits += 2 }
            if ($Ufm -band [System.IO.UnixFileMode]::OtherExecute) { $bits += 1 }
            return $bits
        }

        # Parse one symbolic clause (who op perms, e.g. u+x, go-w, a=rw)
        function ConvertTo-SymbolicClause {
            param([string]$Clause)
            if ($Clause -notmatch '^([ugoa]*)([+-=])([rwx]*)$') { return $null }
            $who = $Matches[1]
            if (-not $who) { $who = 'a' }
            $op = $Matches[2]
            $permStr = $Matches[3]
            if (-not $permStr -and $op -eq '=') { return $null }

            $permBits = 0
            foreach ($c in $permStr.ToCharArray()) {
                switch ($c) {
                    'r' { $permBits += 292 }  # 444 octal: r for u+g+o
                    'w' { $permBits += 146 }  # 222 octal
                    'x' { $permBits += 73 }   # 111 octal
                }
            }
            return @{ Who = $who; Op = $op; Perms = $permBits }
        }

        function Invoke-SymbolicApply {
            param([int]$Current, [hashtable[]]$Clauses)
            $bits = $Current
            foreach ($cl in $Clauses) {
                $target = 0
                $mask = 0
                foreach ($c in $cl.Who.ToCharArray()) {
                    switch ($c) {
                        'u' { $target = $target -bor ((($cl.Perms -shr 6) -band 7) * 64); $mask = $mask -bor 448 }
                        'g' { $target = $target -bor ((($cl.Perms -shr 3) -band 7) * 8); $mask = $mask -bor 56 }
                        'o' { $target = $target -bor ($cl.Perms -band 7); $mask = $mask -bor 7 }
                        'a' { $target = $target -bor $cl.Perms; $mask = $mask -bor 511 }
                    }
                }
                $target = $target -band $mask
                switch ($cl.Op) {
                    '+' { $bits = $bits -bor $target }
                    '-' { $bits = $bits -band (-bnot $target) }
                    '=' { $bits = ($bits -band (-bnot $mask)) -bor $target }
                }
            }
            return $bits
        }

        # Resolve the effective mode
        $octalBits = $null
        $clauses = @()

        if ($Reference) {
            if (-not (Test-Path -LiteralPath $Reference)) {
                $ex = [System.IO.FileNotFoundException]::new("chmod: cannot stat '$Reference': No such file or directory")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'ChmodReferenceNotFound', 'ObjectNotFound', $Reference)
                $PSCmdlet.ThrowTerminatingError($err)
            }
            if ($isUnix) {
                $refBits = ConvertFrom-UnixFileMode -Ufm ([System.IO.File]::GetUnixFileMode((Resolve-Path -LiteralPath $Reference).Path))
                if ($Mode -match '^[0-7]{3,4}$') {
                    # --reference before target: first positional was actually the target
                    $Path = @($Mode) + @($Path)
                } else {
                    $octalBits = $refBits
                }
            } else {
                Write-Warning 'chmod: --reference is not supported on Windows; ignoring'
                return
            }
        }

        if ($null -eq $octalBits -and $Mode) {
            if ($Mode -match '^[0-7]{3,4}$') {
                $octalBits = ConvertTo-BitsFromDigits -Octal $Mode
            } else {
                foreach ($clauseStr in ($Mode -split ',')) {
                    $cl = ConvertTo-SymbolicClause -Clause $clauseStr.Trim()
                    if (-not $cl) {
                        $ex = [System.ArgumentException]::new("chmod: invalid mode '$Mode'")
                        $err = [System.Management.Automation.ErrorRecord]::new($ex, 'ChmodInvalidMode', 'InvalidArgument', $Mode)
                        $PSCmdlet.ThrowTerminatingError($err)
                    }
                    $clauses += $cl
                }
            }
        }

        function Invoke-SetBits {
            param([string]$ResolvedPath, [int]$Bits)

            if ($isUnix) {
                [System.IO.File]::SetUnixFileMode($ResolvedPath, (ConvertTo-UnixFileMode -Bits $Bits))
            } else {
                # Windows: only basic read-only mapping; never crash
                try {
                    $item = Get-Item -LiteralPath $ResolvedPath -Force
                    $item.IsReadOnly = (($Bits -band 128) -eq 0)
                } catch { }
            }
        }

        function Invoke-ChmodTarget {
            param([string]$Target)

            if (-not (Test-Path -LiteralPath $Target)) {
                $ex = [System.IO.FileNotFoundException]::new("chmod: cannot access '$Target': No such file or directory")
                $err = [System.Management.Automation.ErrorRecord]::new($ex, 'ChmodPathNotFound', 'ObjectNotFound', $Target)
                $PSCmdlet.WriteError($err)
                return
            }

            $items = @(Get-Item -LiteralPath $Target -Force)
            if ($Recursive) {
                $items += @(Get-ChildItem -LiteralPath $Target -Recurse -Force -ErrorAction SilentlyContinue)
            }

            foreach ($item in $items) {
                $resolved = $item.FullName

                if ($isUnix) {
                    try {
                        $currentBits = ConvertFrom-UnixFileMode -Ufm ([System.IO.File]::GetUnixFileMode($resolved))
                    } catch {
                        $PSCmdlet.WriteError("chmod: cannot access '$resolved'")
                        continue
                    }
                } else {
                    $currentBits = 420  # 644 octal assumption on Windows
                }

                if ($null -ne $octalBits) {
                    $newBits = $octalBits
                } else {
                    $newBits = Invoke-SymbolicApply -Current $currentBits -Clauses $clauses
                }

                $changed = ($newBits -ne $currentBits)

                if ($VerboseOutput) {
                    Write-Output ("mode of '$resolved' changed to $(ConvertTo-DigitsFromBits -Bits $newBits)")
                } elseif ($ChangesOnly -and $changed) {
                    Write-Output ("mode of '$resolved' changed to $(ConvertTo-DigitsFromBits -Bits $newBits)")
                }

                Invoke-SetBits -ResolvedPath $resolved -Bits $newBits
            }
        }
    }

    process {
        foreach ($p in @($Path)) {
            $resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($p)
            Invoke-ChmodTarget -Target $resolvedPath
        }
    }
}
