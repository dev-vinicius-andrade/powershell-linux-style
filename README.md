<div align="center">

If you support my work and want to keep me motivated to continue developing useful open source tools, consider leaving a GitHub star. ⭐ And if you really think it is worth it, support me by [buying me a coffee](https://buymeacoffee.com/andradev.io). ☕

<a href="https://buymeacoffee.com/andradev.io"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="48"></a>

</div>

# powershell-linux-style

GNU-style Linux commands for PowerShell 7+. Each function wraps a native cmdlet or binary under its familiar Linux name, with matching flags and pipeline behavior — **experience parity, not emulation**.

![tests](https://img.shields.io/badge/pester%20tests-666%20passing-brightgreen) ![pwsh](https://img.shields.io/badge/pwsh-7.0%2B-blue)

## Why

You live in Linux terminals all day, then open a PowerShell prompt and `ls -la` fails, `grep -rn` needs different syntax, and `tail -f` doesn't exist. This module gives pwsh 7+ the same muscle memory: same command names, same flags, same pipeline expectations.

## Install

One line (pwsh 7+ on Windows, Linux, macOS):

```powershell
irm https://raw.githubusercontent.com/dev-vinicius-andrade/powershell-linux-style/main/install.ps1 | iex
```

That downloads the module into your per-user module path — no `Import-Module` needed afterwards, commands auto-load in new pwsh sessions.

Other channels:

- **PowerShell Gallery** (once published): `Install-Module powershell-linux-style -Scope CurrentUser`
- **Chocolatey** (once the package is live): `choco install powershell-linux-style`
- **From source**: clone the repo, then `Import-Module ./powershell-linux-style/powershell-linux-style.psd1 -Force`

Publishing specs for the Gallery and Chocolatey live in `scripts/` and `packaging/`. winget does not handle PowerShell modules cleanly, so the one-liner and the Gallery are the primary paths.

## Quick start

```powershell
# Linux-style listing
ls -la

# Search files the GNU way
grep -rn "TODO" ./src

# Watch a log live
tail -f app.log

# Pipeline chains work exactly like bash
cat *.log | grep -i error | sort -u | head -n 20

# Count, cut, awk — the classics
wc -l *.ps1
ps | awk '{ print $1, $NF }'
cut -d , -f 1,3 data.csv
```

## The commands (51)

| Category | Commands |
|---|---|
| File viewing | `cat`, `head`, `tail` (`tail -f` follows for real), `less`, `more` |
| Text processing | `grep`, `sed`, `awk` (subset), `cut`, `sort`, `uniq`, `wc` |
| File ops | `ls`, `find`, `touch`, `mkdir`, `rm`, `cp`, `mv`, `chmod`, `du` |
| System / processes | `which`, `env`, `ps`, `kill`, `df`, `mlc` |
| Network | `curl`, `wget`, `ping`, `ip`, `ifconfig` |
| Archive | `tar` |
| Shell / session | `echo`, `pwd`, `date`, `hostname`, `whoami`, `clear` |

## Redirection

Output redirection is native PowerShell, same as Linux:

- `>` overwrites the file; `>>` appends to it.

```powershell
ls > listing.txt
ls >> listing.txt
```

Input redirection has no `<` operator in PowerShell. Pipe the file in with the `input` helper instead:

```powershell
# Linux: grep -i error < app.log
input app.log | grep -i error
```

For a heredoc (`<<`), use a PowerShell here-string piped into the command:

```powershell
# Linux: grep -i error <<EOF ... EOF
@"
error
warning
"@ | grep -i error
```

Highlights:

- **Pipeline-native** — every command works in `|` chains and emits objects or strings PowerShell expects
- **GNU flags** — `ls -la`, `grep -rni`, `sort -rn -k2`, `tail -n 20`
- **Real follow mode** — `tail -f` polls for appended lines, resets on truncation/rotation
- **Pester-tested** — 666 passing tests, one suite per command

## Documented deviations

PowerShell semantics differ from bash in places; the module documents each in comment-based help:

- **Bundled short flags supported** — `ls -la`, `grep -rn` and friends bind through a module wrapper; multi-char aliases like `ls -rev` are untouched
- **Case-insensitive aliases** — where GNU flag pairs differ only in case (`-s`/`-S`), one meaning wins and the other gets a long name: `tar -ChangeDir` instead of `-C`, `curl -RemoteName` instead of `-O`, `less -ChopLongLines` instead of `-S`
- **`chmod`** — real Unix modes on Linux/macOS via `UnixFileMode`; on Windows maps only read-only attributes (with a warning)
- **`sed -i`** — in-place editing not yet supported (warns and ignores)
- **`awk`** — simplified: field extraction (`{ print $1, $NF }`), patterns, `NR`/`NF`; not a full awk

## Development

```powershell
# Run all tests
Invoke-Pester -Path tests/

# One command's suite
Invoke-Pester -Path tests/commands/grep.Tests.ps1

# Lint (requires PSScriptAnalyzer)
Invoke-ScriptAnalyzer -Path src/ -Recurse
```

Structure: one `.ps1` per command under `src/commands/`, dot-sourced by `powershell-linux-style.psm1`; shared helpers in `src/helpers/`; Pester tests mirror the layout under `tests/`.

See [CLAUDE.md](CLAUDE.md) for authoring conventions, and [docs/](docs/) for the GitHub Pages site (React + Vite, deploys at `/powershell-linux-style/`).

## License

MIT.
