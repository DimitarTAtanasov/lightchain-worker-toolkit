# Onboarding — deep dive on the 9 phases

The toolkit's `00-*` through `08-*` scripts walk you through onboarding. This document explains **what each phase does**, **what the script changes**, and **how to verify success** before moving on. Use it as a reference when something doesn't behave the way you expect.

## Conventions used below

- PowerShell (Windows) commands use `\` path separators and `$env:VAR` references. Scripts live in `scripts/powershell/`.
- Bash (Linux/macOS) commands use `/` path separators and `$VAR` references. Scripts live in `scripts/bash/`.
- "WORKER_*" refers to the worker wallet (created by Phase 00). "FUNDER_*" refers to your existing wallet holding LCAI.

## Cost summary (mainnet)

| Item                          | Amount                            | Reversible?                                                          |
| ----------------------------- | --------------------------------- | -------------------------------------------------------------------- |
| Stake                         | 50,000 LCAI                       | Yes — `deregister` returns it to worker wallet (minus any slashing). |
| Funding tx gas                | < 0.01 LCAI                       | No (spent on gas).                                                   |
| Registration tx gas           | < 0.05 LCAI                       | No.                                                                  |
| Gas buffer in worker wallet   | ~5 LCAI (recommended)             | Yes — sweep when no longer needed.                                   |
| Per-job ack + complete gas    | < 0.001 LCAI per job              | No.                                                                  |
| **Total upfront**             | **~50,005 LCAI**                  |                                                                      |

## Phase 00 — Generate a fresh worker key

**Script:** [`00-generate-key.ps1`](../scripts/powershell/00-generate-key.ps1) / [`00-generate-key.sh`](../scripts/bash/00-generate-key.sh)

Creates a brand-new secp256k1 keypair using `cast wallet new`, sanity-checks that the private key derives back to the printed address, and persists both to `scripts/{powershell,bash}/secrets.{ps1,env}`.

### Why a fresh key, not your existing wallet

The worker key has to sit inside a Docker container alongside its keystore password (passed via env var). Treat it as **working capital** — comfortable with the risk that one machine compromise empties it. Your funder wallet (the one holding 50,000+ LCAI) stays separate, on a different device, ideally a hardware wallet.

### What the script writes

```powershell
# scripts/powershell/secrets.ps1   (auto-created, ACL'd to current user)
$env:WORKER_PASSWORD = "<some random 32-char base64>"
$env:FUNDER_PRIVKEY  = "<you fill this in>"
$env:WORKER_ADDR     = "0x6BE49BaaE83C555673Cc8fC4334B5a809821AbFD"
$env:WORKER_PRIVKEY  = "0xc9fb49337c815315f32d0cf673438136f7fcb8132f2ab18c50a5b85082503387"
```

The PowerShell version also runs:

```powershell
$acl = Get-Acl scripts\powershell\secrets.ps1
$acl.SetAccessRuleProtection($true, $false)
$acl.ResetAccessRule((New-Object FileSystemAccessRule($env:USERDOMAIN + '\' + $env:USERNAME, "FullControl", "Allow")))
Set-Acl scripts\powershell\secrets.ps1 $acl
```

which strips inherited ACLs and grants Full Control to only the current user. The Bash version uses `chmod 600` for the same effect.

### Verify

```powershell
cast wallet address --private-key $env:WORKER_PRIVKEY
# must print $env:WORKER_ADDR
```

## Phase 01 — Resolve protocol contract addresses

**Script:** [`01-resolve-addresses.ps1`](../scripts/powershell/01-resolve-addresses.ps1) / [`01-resolve-addresses.sh`](../scripts/bash/01-resolve-addresses.sh)

Reads two values from the on-chain `WorkerRegistry` predeploy:

```solidity
function aiConfig() external view returns (address);
function jobRegistry() external view returns (address);
```

The toolkit calls `cast call` for each, then persists the results to `scripts/{powershell,bash}/resolved.{ps1,env}` so subsequent scripts can pick them up.

### Why resolve dynamically vs hardcoding

`AIConfig` and `JobRegistry` are **upgradeable proxies**. The implementation contracts change on protocol upgrades; the proxy addresses stay stable. Reading them through `WorkerRegistry` (which is a genesis predeploy at `0x...001002` and will never change) guarantees you always get the latest live addresses without needing to update this toolkit.

### Verify

```powershell
Write-Host "AI_CONFIG_ADDRESS    = $env:AI_CONFIG_ADDRESS"
Write-Host "JOB_REGISTRY_ADDRESS = $env:JOB_REGISTRY_ADDRESS"
# As of 2026-05-19 on mainnet:
#   AI_CONFIG_ADDRESS    = 0x24D11533C354092ed6E18b964257819cE78Ce77D
#   JOB_REGISTRY_ADDRESS = 0xfB15F90298e4CcD7106E76fFB5e520315cC42B0b
```

## Phase 02 — Prepare Ollama

**Script:** [`02-prepare-ollama.ps1`](../scripts/powershell/02-prepare-ollama.ps1) / [`02-prepare-ollama.sh`](../scripts/bash/02-prepare-ollama.sh)

Confirms Ollama is reachable at `127.0.0.1:11434`, pulls `llama3:8b` if missing (~4.7 GB), and creates the `llama3-8b` alias via `ollama cp llama3:8b llama3-8b`.

### Why the alias

The on-chain model name registered by the worker is `llama3-8b` (with a hyphen), but Ollama's canonical name for Meta's Llama 3 8B is `llama3:8b` (with a colon). The `ollama cp` creates a local alias so both names resolve to the same underlying weights. After this you can call either:

```bash
curl -X POST http://127.0.0.1:11434/api/generate -d '{"model":"llama3-8b","prompt":"hello","stream":false}'
curl -X POST http://127.0.0.1:11434/api/generate -d '{"model":"llama3:8b","prompt":"hello","stream":false}'
# both work, both hit the same .gguf file
```

### Verify

```bash
ollama list
# NAME              ID              SIZE      MODIFIED
# llama3:8b         365c0bd3c000    4.7 GB    ...
# llama3-8b:latest  365c0bd3c000    4.7 GB    ...   <- same hash, just aliased
```

## Phase 03 — Pull the worker Docker image

**Script:** [`03-pull-image.ps1`](../scripts/powershell/03-pull-image.ps1) / [`03-pull-image.sh`](../scripts/bash/03-pull-image.sh)

```bash
docker pull us-central1-docker.pkg.dev/lightchain/lightchain-mainnet-public-docker/worker:latest
```

The image is ~95 MB compressed, ~30 MB on disk. Contains both binaries:

- `/bin/lightchain-worker` (~22 MB) — CLI tool used for `import-key`, `register`, `status`, etc.
- `/bin/worker` (~32 MB) — long-running sidecar daemon.

### Verify

```bash
docker images | grep lightchain-mainnet-public-docker/worker
```

## Phase 04 — Import the worker private key into a keystore

**Script:** [`04-import-key.ps1`](../scripts/powershell/04-import-key.ps1) / [`04-import-key.sh`](../scripts/bash/04-import-key.sh)

Runs the worker CLI's `import-key` subcommand inside a one-shot container:

```bash
docker run --rm \
  -v ~/lightchain-worker/keys:/data \
  --entrypoint /bin/lightchain-worker IMAGE \
  import-key \
  --private-key $WORKER_PRIVKEY \
  --password $WORKER_PASSWORD \
  --output /data/eth-keystore
```

This writes a single file at `~/lightchain-worker/keys/eth-keystore/UTC--<timestamp>--<addr>` — a standard Ethereum keystore JSON encrypting the privkey with the password. The toolkit then sanity-checks that the printed address matches `WORKER_ADDR`.

### Verify

```bash
ls ~/lightchain-worker/keys/eth-keystore/
# UTC--2026-05-18T13-47-32.050115786Z--6be49baae83c555673cc8fc4334b5a809821abfd
```

## Phase 05 — Generate the ECDH encryption key

**Script:** [`05-generate-ecdh.ps1`](../scripts/powershell/05-generate-ecdh.ps1) / [`05-generate-ecdh.sh`](../scripts/bash/05-generate-ecdh.sh)

Calls the `keygen` subcommand which derives a P-256 ECDH keypair, stores it at `~/lightchain-worker/keys/worker-encryption.key`, and prints the public key in uncompressed hex form.

This pubkey gets **published on-chain** during Phase 07 so requesters can encrypt prompts to your worker. Stage 3 of job processing uses the private half to derive per-session symmetric keys.

### Verify

```bash
cat ~/lightchain-worker/keys/worker-encryption.key
# (encrypted blob - just confirm the file exists and is ~145 bytes)
ls -la ~/lightchain-worker/keys/worker-encryption.key
```

Save the printed pubkey somewhere — Phase 07 will compare it to what gets put on-chain.

## Phase 06 — Fund the worker wallet

**Script:** [`06-fund-worker.ps1`](../scripts/powershell/06-fund-worker.ps1) / [`06-fund-worker.sh`](../scripts/bash/06-fund-worker.sh)

Sends LCAI from your funder wallet to the worker wallet. Default amount: 50,005 LCAI (50,000 stake + ~5 LCAI gas buffer).

```bash
cast send $WORKER_ADDR \
  --value 50005ether \
  --rpc-url https://rpc.mainnet.lightchain.ai \
  --private-key $FUNDER_PRIVKEY
```

The script:

1. Derives the funder address from `FUNDER_PRIVKEY` and **refuses to send if it equals `WORKER_ADDR`** — that would defeat the whole "fresh worker key" idea.
2. Reads the funder's current balance and aborts if it's below `AMOUNT + 1` LCAI.
3. Asks you to type `send` to confirm (skippable with `FORCE=1`).
4. Sends the tx.
5. Reads the worker's new balance and prints it.

### Where to pass `FUNDER_PRIVKEY`

Three options, from most to least secure:

**A. Session-only env var** (recommended)

```powershell
$env:FUNDER_PRIVKEY = "0x..."          # PowerShell
.\scripts\powershell\06-fund-worker.ps1
```

```bash
read -rs FUNDER_PRIVKEY                 # Bash, type the key, hidden
export FUNDER_PRIVKEY
./scripts/bash/06-fund-worker.sh
```

The key never touches disk.

**B. Interactive prompt** — Just run the script with no `FUNDER_PRIVKEY` set. The Bash version uses `read -rs` (hidden input). The PowerShell version uses `Read-Host -AsSecureString`.

**C. Persist in `secrets.{ps1,env}`** — Edit the file and set `$env:FUNDER_PRIVKEY = "0x..."`. Convenient but the key sits on disk forever; blank it after Phase 06 if you go this route.

### Verify

```powershell
$bal = (cast balance $env:WORKER_ADDR --rpc-url $env:RPC_URL).Trim()
"{0:N4} LCAI" -f ([decimal]$bal / 1e18)
# 50,005.0000 LCAI
```

## Phase 07 — Register on-chain

**Script:** [`07-register.ps1`](../scripts/powershell/07-register.ps1) / [`07-register.sh`](../scripts/bash/07-register.sh)

Calls the worker CLI's `register` subcommand. This is **the point of no return** — 50,000 LCAI moves from the worker wallet into the WorkerRegistry contract and stays locked until you call `deregister`.

What it does on-chain (in a single tx):

1. Reads `AIConfig.minimumStake()` to determine how much to stake (currently 50,000 LCAI; reads dynamically so you don't need to hardcode).
2. Calls `WorkerRegistry.register(stake, ecdhPubkey, supportedModels)` — stakes the LCAI, publishes your ECDH pubkey, and adds each name in `SUPPORTED_MODELS` (after `keccak256` hashing) to your supported-models list.

The toolkit's pre-flight check ensures your worker wallet has ≥ 50,001 LCAI before submitting. Without that buffer, you'd run out of gas mid-tx.

### Verify

```powershell
.\scripts\powershell\status.ps1
# Worker 0x6BE4...: REGISTERED
# On-chain ECDH key: 0x04...
# Local ECDH key:    0x04...
# Keys match:        yes
```

Worker wallet balance should drop from 50,005 to ~5 LCAI:

```powershell
$bal = (cast balance $env:WORKER_ADDR --rpc-url $env:RPC_URL).Trim()
"{0:N6} LCAI" -f ([decimal]$bal / 1e18)
# 4.999851 LCAI   (50,000 staked + tiny gas spent)
```

## Phase 08 — Run the worker sidecar

**Script:** [`08-run-worker.ps1`](../scripts/powershell/08-run-worker.ps1) / [`08-run-worker.sh`](../scripts/bash/08-run-worker.sh)

Starts the long-running daemon in detached mode with `--restart always`. Default behavior also tails the logs (Ctrl-C to detach without stopping the container); pass `-NoTail` / `--no-tail` to skip.

The full env block passed to the container includes all the values from `env.{ps1,sh}` plus `BLOB_MODE=beacon` and `SESSION_KEY_FILE=/data/session-keys.enc`.

### Healthy startup looks like this

```text
INFO worker registration validated — on-chain key matches local key  address=0x6BE4...
WARN ollama model verification failed (non-fatal)  error="missing models on Ollama server: [llama3-8b]"
INFO blob mode: eip-4844 (beacon)
INFO reconciler: pass complete  start=1 safe_head=192830 chunks=39 added=0
INFO authenticated with worker-gateway  expiresAt=...
INFO worker service initialized (gateway mode)  models=1
INFO starting metrics endpoint  addr=127.0.0.1:9101
INFO worker sidecar running (gateway mode) — waiting for shutdown signal
INFO release subsystem started  interval=8h0m0s probe_interval=5m0s reconcile_interval=1h0m0s
INFO websocket connected to gateway
```

**The `WARN ollama model verification failed` is benign** — see [troubleshooting.md](./troubleshooting.md#warn-ollama-model-verification-failed). It's a strict-string match against Ollama's `/api/tags` which always reports tagged names like `llama3-8b:latest`.

The three lines you actually care about:

1. `worker registration validated`
2. `authenticated with worker-gateway`
3. `websocket connected to gateway`

Once those appear, your worker is online and eligible for routing.

### Verify

```bash
docker ps --filter name=lightchain-worker
# NAMES               STATUS         IMAGE
# lightchain-worker   Up 2 minutes   us-central1-docker.pkg.dev/.../worker:latest

docker inspect lightchain-worker --format '{{.RestartCount}}'
# 0   (should stay 0 - any restarts indicate a problem)
```

## What's next

Onboarding's done. Head to [`docs/operations.md`](./operations.md) for day-2 ops:

- Monitoring jobs as they arrive
- Sweeping rewards off the worker wallet
- Stopping / restarting cleanly
- Deregistering and recovering your stake
