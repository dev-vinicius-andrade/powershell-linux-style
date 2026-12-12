# Continue: powershell-linux-style

Read `HANDOFF.md` in this repo first. It has the full checklist of what was done and what remains.

## Immediate next step

Decide on F4 (Chocolatey claim): either tag `v0.1.0` and publish to PSGallery + Chocolatey, or soften the site's install copy to remove the Chocolatey line until published. Ask the user which path.

## Push required

Commit `1c9695f` (HANDOFF.md) is local only — push failed because github.com:22 is not in this host's managed network allowlist. Push when network access is available:

```bash
git push origin main
```

## Optional follow-ups (from HANDOFF.md)

- Free-typed command input in playground
- `/impeccable document` to create DESIGN.md
- Re-run `/impeccable critique` after changes
- `sed -i` in-place editing
- PSScriptAnalyzer in CI