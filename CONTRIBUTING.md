# Contributing

Thanks for thinking about contributing. This toolkit exists because the official Lightchain docs leave several real-world gotchas undocumented — every contribution that captures one more sharp edge or makes the onboarding flow gentler is genuinely valuable.

## What we want

Strong yes:

- **Bug fixes** in the PowerShell / Bash scripts
- **New `troubleshooting.md` entries** for failure modes you actually hit (with the exact log line and the actual fix)
- **Cross-platform compatibility** improvements (especially Linux distros we haven't tested)
- **Hardening recommendations** for `docs/security.md`
- **Translations** of the docs to other languages
- **Refactors** that reduce surface area without losing capability

Strong no:

- **Anything that silently changes on-chain behavior** (different default stake, different model name, hidden auto-deregister, etc.). On-chain actions cost real money — they must remain explicit.
- **Speculative features** without a clear user problem they solve.
- **Adding new dependencies** without a strong justification. The current toolkit only needs Docker, Ollama, and Foundry — let's keep it that lean.

## Workflow

```bash
# 1. Fork the repo on GitHub, then clone your fork
git clone https://github.com/YOUR_USERNAME/lightchain-worker-toolkit.git
cd lightchain-worker-toolkit

# 2. Create a branch
git checkout -b fix/short-description-of-change

# 3. Make your changes (see "Code style" below)

# 4. Verify nothing is broken
#    - lint scripts (see Linting section)
#    - if you changed a phase script, run it against testnet to verify

# 5. Commit and push
git add -A
git commit -m "fix: short imperative description"
git push -u origin fix/short-description-of-change

# 6. Open a PR against main on the upstream repo
```

## Code style

### PowerShell

- Approved verbs only (`Get-`, `Set-`, `Invoke-`, etc.). Run `Get-Verb` to see the canonical list.
- Strict mode at the top of every script: `Set-StrictMode -Version Latest`.
- Use `$env:VAR` (env vars) for cross-script values; never `$VAR` for cross-script state.
- Use `Write-Host -ForegroundColor` for human-facing output, not `Write-Output`.
- Use single quotes for static strings, double quotes only when you need interpolation.
- Source common helpers via `. (Join-Path $PSScriptRoot "common.ps1")` — never an absolute path.

### Bash

- `set -euo pipefail` at the top of every script.
- `_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"` for locating sibling scripts.
- POSIX-ish where possible; bashisms are fine but document them.
- Run `shellcheck` on every file you touch — see Linting.
- Use the `_cyan` / `_green` / `_yellow` / `_red` helpers from `common.sh` for colored output.

### Markdown

- 80-100 char soft wrap, one sentence per line is preferred for clean diffs.
- All file path references use backticks: `scripts/powershell/env.ps1`.
- All env var references use backticks: `$env:WORKER_ADDR`.
- All command examples in language-tagged code blocks.
- All cross-doc links are relative: `[onboarding](./onboarding.md)`, not absolute.

## Linting

Before submitting a PR, run these locally:

### PowerShell — PSScriptAnalyzer

```powershell
Install-Module -Name PSScriptAnalyzer -Scope CurrentUser -Force
Invoke-ScriptAnalyzer -Path scripts\powershell -Recurse -Severity Warning
```

CI runs the same on every PR. Address all `Warning` and `Error` rows; `Information` is informational.

### Bash — shellcheck

```bash
# Ubuntu/Debian: sudo apt install shellcheck
# macOS:        brew install shellcheck
shellcheck scripts/bash/*.sh
```

Some warnings are intentional (e.g. `# shellcheck disable=SC2206` for `IFS`-splitting tricks). Comment-disable selectively; never blanket-suppress.

### Markdown

```bash
npx markdownlint-cli2 "**/*.md" "#node_modules"
```

## Testing changes

We don't have an automated test harness (yet — see `examples/` for the start of a docker-compose setup that could host one). For now, the manual test plan is:

| Change touches             | Manual verification                                                       |
| -------------------------- | ------------------------------------------------------------------------- |
| `env.{ps1,sh}`             | Run `01-resolve-addresses` and verify it still works on both networks     |
| Any phase script           | Run the affected phase against testnet (free LCAI from faucet)            |
| Container env (Phase 08)   | Restart container and confirm all 3 "healthy" log lines appear            |
| Docs                       | Render with GitHub's preview to check link integrity                      |
| New troubleshooting entry  | Confirm the symptom-to-fix actually resolves the issue you described      |

If your change is invasive (new env var, new script, new dependency), describe your test plan in the PR description.

## Commit messages

Conventional Commits style preferred but not enforced:

```text
fix: handle host.docker.internal IPv6-first on Windows
docs: add stage 5 hash-mismatch entry to troubleshooting
feat: add sweep-rewards --dry-run
refactor: pull docker-args building into helper
```

If your PR is a single conceptual change, squash to one commit. Multiple independent changes? Split into separate PRs.

## Releasing

(Maintainer-only.) See [`CHANGELOG.md`](./CHANGELOG.md) for the version log. We tag releases as `vMAJOR.MINOR.PATCH` and follow semver — major versions for breaking script API or env var changes, minor for new features, patch for fixes.

## Code of conduct

Be kind. Disagree about technical decisions on the technical merits, not personally. Maintainers reserve the right to lock or remove discussions that degenerate.

## License

By contributing, you agree your work is licensed under the [MIT License](./LICENSE) and that you have the right to license it.
