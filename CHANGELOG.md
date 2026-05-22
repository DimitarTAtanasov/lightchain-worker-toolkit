# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Bash scripts (`scripts/bash/`) — full parity with the PowerShell flow, for Linux and macOS users.
- `docs/architecture.md` — sequence diagram of the 8-stage job lifecycle, component glossary, and the metrics reference.
- `docs/installation-{windows,linux,macos}.md` — per-OS install guides with verified commands.
- `docs/onboarding.md` — deep dive on each of the 9 onboarding phases.
- `docs/operations.md` — day-2 runbook: monitoring, sweeping, restart, deregister.
- `docs/troubleshooting.md` — 16 named failure modes with symptoms and fixes, in order of frequency.
- `docs/security.md` — threat model and hardening recommendations.
- `docs/faq.md` — common questions.
- `examples/systemd/lightchain-worker.service` — systemd unit for unattended Linux operation.
- GitHub Actions for PowerShell + Bash linting.
- Issue and PR templates.

### Fixed

- `SUPPORTED_MODELS` default switched from `llama3-8b:latest` back to `llama3-8b`. The `:latest` suffix passed the local startup health check but caused every routed job to fail at stage 5 because `keccak256("llama3-8b:latest")` doesn't match the on-chain registered model hash (`keccak256("llama3-8b") = 0xf4a414fa...`). See [troubleshooting issue #1](./docs/troubleshooting.md#1-model-hash-mismatch-stage-5-failure).
- `OLLAMA_URL` on Windows now defaults to the explicit IPv4 `http://192.168.65.254:11434` rather than `host.docker.internal`. On Docker Desktop for Windows, the latter resolves IPv6-first, which can stall Go's HTTP client. See [troubleshooting issue #9](./docs/troubleshooting.md#9-windows-host.docker.internal-ipv6-first).
- `08-run-worker.ps1` now accepts `-NoTail` to skip the blocking `docker logs -f` call after starting the container (useful in automation).
- `07-register.ps1` now accepts `-Force` to skip the `Type 'register' to confirm` prompt (for non-interactive flows).
- `deregister.ps1` now accepts `-Force` for the same reason.

### Changed

- Project layout: PowerShell scripts moved from `scripts/*.ps1` to `scripts/powershell/`, with `scripts/bash/` added alongside.
- `WORKER_PASSWORD` is now generated as a 32-character cryptographically random string on first run of `00-generate-key.ps1`, instead of relying on the user to choose one.
- `secrets.{ps1,env}` is created with restrictive ACLs (Windows: current user only via `Set-Acl`; Linux/macOS: `chmod 600`) automatically.
- Debug `+ docker run ...` echoes from `Invoke-Worker` now redact `WORKER_KEYSTORE_PASSWORD` and `--private-key` values.

## [0.1.0] — 2026-05-18

Initial PowerShell port of the [official Lightchain worker onboarding](https://workers-testnet.lightchain.ai/run-node).

### Added

- `scripts/*.ps1` covering phases 00-08 (key gen, contract resolve, ollama prep, image pull, key import, ECDH gen, fund, register, run).
- `scripts/status.ps1`, `scripts/stop.ps1`, `scripts/deregister.ps1`, `scripts/sweep-rewards.ps1`, `scripts/tail-jobs.ps1` for day-2 ops.
- `scripts/common.ps1` with shared `Invoke-Worker` helper.
- `scripts/env.ps1` for network selection (mainnet/testnet) and shared config.
- `scripts/secrets.example.ps1` template for user-managed secrets.
- Basic `README.md` and `.gitignore`.
