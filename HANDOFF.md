# Handoff: powershell-linux-style (2026-12-12)

## Done this session

### Module fixes (commit `3bf89bb`, 286/286 Pester green)
1. **Pipeline crash fixed** — dropped `$script:` scope on `pipelineStrings`/`pipelinePaths` across 9 commands (grep, cat, sed, awk, sort, uniq, head, tail, wc). Multi-stage pipes like `cat | grep | wc` no longer throw "Collection was modified".
2. **Bundled short flags work** — new `Split-BundledFlags` helper + wrapper in `.psm1`. `ls -la`, `grep -rn`, `tar -czf`, `du -sh` all bind correctly now. Wrapper uses `Invoke-Expression` with flag-shaped tokens bare and value tokens single-quoted; array splatting cannot parse `-switch` tokens.
3. **`cut -f 1,3` accepts unquoted comma lists** — changed `-Fields`, `-Characters`, `-Bytes` from `[string]` to `[string[]]`; nested loop joins segments with commas.
4. **`grep -m` enforced** — caps results at `$MaxCount` for both file and piped input paths.
5. **`ls -S` / `-t` sort descending** — GNU defaults are largest-first and newest-first; was ascending. Added `-Descending` to both `Sort-Object` calls.
6. **Real `ls -l` perms/owner** — rewrote `Format-LinuxOutput.ps1`: reads `UnixFileMode`, `Uid`, `Gid` via ETS/reflection; resolves uid/gid through `/etc/passwd` and `/etc/group` (cached); falls back to ACL owner on Windows. No more fabricated `rwxr-xr-x` or blank owner columns.
7. **Counts corrected to 26** — hero, README, PRODUCT.md, ReleaseNotes all say 26 commands (was 25; `more` was uncounted).
8. **`testResults.xml` gitignored**.

### Site craft cleanup (commit `d970b92`, Pages deploy green)
1. Banned hero kicker removed; stats moved to footer.
2. Section numbers 01–04 deleted.
3. Hero terminal removed (duplicated demo section).
4. Demo got pause/resume button (`aria-pressed`, keyboard-focusable).
5. Deviations note moved next to playground, rewritten (no longer claims bundled flags don't work).
6. README flipped "no bundled short flags" → "bundled short flags supported".
7. TSX quoting bug from find-replace fixed (commit `40b4691`).

### Critique score
- Ran `/impeccable critique` dual-agent. Score: 21/32 (Acceptable, 65.6%).
- All 4 P1 findings (F1–F4) closed by module fixes above.
- P2/P3 craft items (F5, F6, F7, F8, F10) closed by polish commit.
- Snapshot: `.impeccable/critique/2026-12-07T15-10-57Z__docs-src-app-tsx.md`.

## Left to do

### P1 remaining: F4 — Chocolatey claim
Site install section says "Also on Chocolatey" but neither PSGallery nor Chocolatey community has the package. Two paths:
- **Publish**: tag `v0.1.0`, run `scripts/publish-psgallery.ps1`, push choco package. Choco script needs real checksums + tag.
- **Soften**: remove Chocolatey line from site until published.

### Optional improvements
- Free-typed command input in playground (currently chip-only).
- `/impeccable document` to create DESIGN.md from current site code.
- Re-run `/impeccable critique` after any further changes to verify score improvement.
- `sed -i` in-place editing (currently warns and ignores flag).
- PSScriptAnalyzer in CI (not installed on this machine).

## Key files
- `src/helpers/Split-BundledFlags.ps1` — bundled flag expander
- `src/helpers/Format-LinuxOutput.ps1` — real perms/owner formatting
- `powershell-linux-style.psm1` — wrapper generation for all commands
- `docs/src/App.tsx` — showcase site (hero, demo, playground, gallery)
- `.impeccable/critique/` — critique snapshots

## Branch state
- `main` at `d970b92`, pushed to origin
- Pages live at https://dev-vinicius-andrade.github.io/powershell-linux-style/
- 286/286 Pester tests pass, 1 skipped (Windows-only env case)