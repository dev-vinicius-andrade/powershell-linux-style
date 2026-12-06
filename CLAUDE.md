# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Vision

PowerShell module that brings Linux/Bash muscle memory to Windows. Each function wraps or aliases a native PowerShell cmdlet to match Linux command names, flags, and output behavior as closely as possible. The goal is *experience parity*, not feature-for-feature reimplementations.

## Architecture

- **Module manifest** (`*.psd1`) + **root module** (`*.psm1`) at repo root
- One `.ps1` file per Linux command under `src/commands/`, dot-sourced by the `.psm1`
- Shared helpers (output formatting, flag translation, error mapping) under `src/helpers/`
- Pester tests mirror source layout under `tests/`

## Development Commands

```powershell
# Load module locally without installing
Import-Module ./powershell-linux-style.psd1 -Force

# Run all tests
Invoke-Pester -Path tests/

# Run a single test file
Invoke-Pester -Path tests/commands/grep.Tests.ps1

# Lint / style check (requires PSScriptAnalyzer)
Invoke-ScriptAnalyzer -Path src/ -Recurse
```

## Conventions for New Commands

1. **Name the file after the Linux command** (`grep.ps1`, `ls.ps1`, `awk.ps1`).
2. **Accept pipeline input** — every command must work in `|` chains.
3. **Map flags explicitly** — translate common GNU flags to PowerShell parameters; document unmapped flags in comment-based help.
4. **Output objects, not strings** — preserve rich PowerShell objects so downstream piping works. Only format for display when the Linux equivalent always prints text.
5. **Handle errors Linux-style** — write to stderr via `[Console]::Error.WriteLine()` or `Write-Error`; avoid throwing unless the real command would exit non-zero.
6. **Add Pester tests covering**: basic usage, piped input, key flag combinations, and error cases.

## Testing Notes

- Tests run on PowerShell 7+ (cross-platform). Do not assume Windows-only cmdlets.
- Use `InModuleScope` sparingly; prefer testing through the public function interface.
- Mock external commands (`Get-ChildItem`, `Select-String`) rather than filesystem state when possible.