# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack

delegated: React + Vite, static bundle deployed to GitHub Pages at `/powershell-linux-style/` (user invoked /develop:react; public showcase site).

## Users

Windows developers and PowerShell users who miss Linux/Bash muscle memory (`ls -la`, `grep -rn`, `tail -f`). Secondary: the repo owner (Vinicius) as author. (Confirmed by the author, 2026-12-07.)

## Product Purpose

Showcase site for the `powershell-linux-style` PowerShell module: brings GNU-style Linux commands (`ls`, `grep`, `cat`, `tail -f`, `find`, `sed`, `awk`, ...) to PowerShell 7+. The site walks a visitor from installation (irm one-liner, Chocolatey, or winget) through everyday usage examples to a complete command reference.

## Positioning

"Your Linux muscle memory, now native in PowerShell" — a tested (277 Pester tests) GNU-parity layer for pwsh 7+. Experience parity, not emulation; every command works in pipelines and emits objects/strings PowerShell expects. Benefit-led framing; no market-exclusivity claims. (Angle confirmed by the author, 2026-12-07.)

## Operating Context

- Module repo: `github/dev-vinicius-andrade/powershell-linux-style` (GitHub Pages serves from this repo at `/powershell-linux-style/`).
- Real facts on hand: 26 commands, ~286 passing Pester tests, pwsh 7+ required, alias quirks (`-ChangeDir` on tar, `-RemoteName` on curl); GNU bundled short flags work via the module wrapper (`ls -la` binds as `ls -l -a`).
- Install decision (author, 2026-12-07): the site presents three official install paths — the `irm ... | iex` one-liner, Chocolatey, and winget. Repo status: `install.ps1` and Chocolatey packaging exist; a winget manifest does not yet, and README/packaging docs still say winget is not supported. Close that gap before shipping winget copy on the site.

## Capabilities and Constraints

- Commands: ls, grep, cat, head, tail, wc, sort, uniq, find, touch, rm, cp, mv, mkdir, which, env, cut, sed, awk, du, chmod, tar, curl, wget, less, more.
- All commands pipeline-compatible; most text commands use a dual-input pattern (paths + piped strings).
- Site must build statically (`vite build`) with base path `/powershell-linux-style/`.

## Evidence on Hand

- Test counts and command flags from the repo's CLAUDE.md, psd1 manifest, and test files. No testimonials or download stats exist; none may be invented.

## Product Principles

1. Show, don't tell — every claim is a runnable terminal example.
2. Terminal-native aesthetic: dark-first, monospace-led.
3. Honest parity: document where PowerShell semantics differ.
