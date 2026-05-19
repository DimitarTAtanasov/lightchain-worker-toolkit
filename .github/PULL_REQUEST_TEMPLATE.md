<!--
Thanks for opening a PR! Please fill in the sections below.

If this is a tiny change (typo, minor doc fix), feel free to delete most of this
and just describe the change in a sentence.
-->

## Summary

<!-- 1-3 bullet points describing what this PR does and WHY. -->

-
-

## Type of change

- [ ] Bug fix (non-breaking change that fixes an issue)
- [ ] New feature (non-breaking change that adds functionality)
- [ ] Breaking change (env var rename, script signature change, etc.)
- [ ] Documentation only
- [ ] CI / repo hygiene

## Test plan

<!-- How did you verify this works? Be specific. -->

- [ ] Ran `Invoke-ScriptAnalyzer` (for PowerShell changes)
- [ ] Ran `shellcheck` (for Bash changes)
- [ ] Ran the affected phase script against testnet
- [ ] Started + stopped the container with the new code
- [ ] N/A — docs-only change

## Linked issues

<!-- Fixes #123, related to #456 -->

## Reviewer checklist

- [ ] Code style follows [CONTRIBUTING.md](../CONTRIBUTING.md#code-style)
- [ ] New env vars are documented in `docs/onboarding.md` AND `examples/env.example`
- [ ] CHANGELOG.md updated under `## [Unreleased]`
- [ ] No secrets, private keys, or addresses committed
