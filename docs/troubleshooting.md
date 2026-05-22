# Troubleshooting

Every gotcha we hit setting up real workers, with the actual log lines and the actual fix. Sorted from most-common to least.

## Quick triage

| Symptom                                                                      | Jump to                                                                                     |
| ---------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| Job arrives, dies at "stage 5 (resolve model)"                               | [Model hash mismatch](#1-model-hash-mismatch-stage-5-failure) — **the #1 issue**            |
| Startup log: `ollama model verification failed (non-fatal)`                  | [Benign WARN](#2-warn-ollama-model-verification-failed)                                     |
| Metrics show `worker_ollama_up = 0` forever                                  | [Red-herring metric](#3-worker_ollama_up-stays-at-0)                                        |
| No jobs ever arrive (hours of silence after `websocket connected`)           | [Cold start vs real bug](#4-no-jobs-arriving)                                               |
| Container restarts repeatedly                                                | [Crash loop diagnosis](#5-container-restart-loop)                                           |
| `Permission denied` pulling worker image                                     | [Image is public — wrong URL](#6-image-pull-permission-denied)                              |
| `AccessDeniedException: 403` pulling genesis files / chain image             | [You're running the wrong stack](#7-403-on-genesis-or-chain-node-image)                     |
| `failed to connect to the docker API at npipe:////./pipe/docker_engine`      | [Docker Desktop not started](#8-docker-engine-not-running)                                  |
| `host.docker.internal` resolves IPv6 only, Ollama unreachable from container | [Windows IPv6 quirk](#9-windows-hostdockerinternal-ipv6-first)                              |
| `cast wallet new` fails, "command not found"                                 | [Foundry not on PATH](#10-foundry-cast-not-on-path)                                         |
| `register` reverts with `Pausable: paused`                                   | [Protocol pause / wait](#11-registration-reverts-with-pausable-paused)                      |
| `register` reverts with `insufficient stake`                                 | [Fund more LCAI](#12-registration-reverts-with-insufficient-stake)                          |
| WS reconnect every hour at the same minute                                   | [Likely benign](#13-hourly-ws-reconnect)                                                    |
| Job arrives, dies at stage 6 with `connection refused`                       | [Ollama not running](#14-stage-6-connection-refused)                                        |
| Job arrives, dies at stage 6 with `model not found`                          | [Wrong Ollama alias](#15-stage-6-model-not-found)                                           |
| Job arrives, dies at stage 1 with `insufficient funds for gas`               | [Worker wallet drained](#16-stage-1-insufficient-funds)                                     |

---

## 1. Model hash mismatch (stage 5 failure)

**Symptom:**

```json
{"level":"ERROR","msg":"job failed","jobID":543,
 "error":"stage 5 (resolve model): no local Ollama model configured for queued model ID \"f4a414fa51803433e9197f32cda96d5cb2ac8269c481eb0262fe2dd11f428848\""}
```

**Cause:** the worker computes `keccak256(name)` for each name in `SUPPORTED_MODELS` to build a local `hash → name` lookup table. When a job arrives, it looks up the incoming `modelHash` (a 32-byte `bytes32`) in that table to resolve which Ollama model to call. If the name you put in `SUPPORTED_MODELS` doesn't byte-for-byte match the name that was originally registered on-chain, the hashes don't match and the lookup fails.

For mainnet `llama3-8b`:

```text
keccak256("llama3-8b")        = 0xf4a414fa51803433e9197f32cda96d5cb2ac8269c481eb0262fe2dd11f428848
keccak256("llama3-8b:latest") = 0xbd1d7bf923df30d48c3259d08bd1308e13f4e6eac563abb2fe02ca84a608b194
keccak256("llama3:8b")        = 0xa4dec912d6dd24b224db8b32c54cea79fc4c2208b29f6937679d17c34672741e
```

If you registered with `SUPPORTED_MODELS=llama3-8b` (the canonical name) and then later restart the container with `SUPPORTED_MODELS=llama3-8b:latest`, the gateway will keep routing you `0xf4a414fa...` jobs but your local table only has `0xbd1d7bf9...` — every job fails at stage 5.

**Fix:** make sure `SUPPORTED_MODELS` is byte-identical to the name registered on-chain. For Lightchain mainnet, that's `llama3-8b` (no tag, no colon).

```powershell
# scripts/powershell/env.ps1
$env:SUPPORTED_MODELS = "llama3-8b"
```

```bash
# scripts/bash/env.sh
export SUPPORTED_MODELS="llama3-8b"
```

Then restart the container:

```powershell
.\scripts\powershell\stop.ps1
.\scripts\powershell\08-run-worker.ps1 -NoTail
```

This is what the toolkit defaults to.

**Why the trap is so easy to fall into**: When you `ollama cp llama3:8b llama3-8b`, Ollama lists the resulting model as `llama3-8b:latest` in `/api/tags`. The natural reaction is "I should match that string in `SUPPORTED_MODELS`". But Ollama's API *also* accepts the bare name `llama3-8b` at `/api/generate` and `/api/show` — it auto-resolves to `:latest` internally. So using the bare name in `SUPPORTED_MODELS` works at inference time (stage 6) **and** matches the on-chain hash (stage 5). The only thing that breaks is the worker's startup strict-string-match (issue #2 below), which is harmless.

## 2. WARN "ollama model verification failed"

**Symptom:** at every container startup:

```text
WARN ollama model verification failed (non-fatal)  error="missing models on Ollama server: [llama3-8b]"
```

**Cause:** the worker does a strict-string equality check between each name in `SUPPORTED_MODELS` and the names returned by `GET http://OLLAMA_URL/api/tags`. Ollama always returns tagged names (`llama3-8b:latest`), so a bare `llama3-8b` in `SUPPORTED_MODELS` never matches the list, and the worker logs this WARN.

**Fix:** ignore it. The worker itself labels it "non-fatal" in the message. The actual inference call at stage 6 sends `{"model": "llama3-8b"}` to Ollama, which auto-resolves to `:latest` without complaint.

**Why we can't silence it cleanly:** there's no env var to disable the check. We grepped the binary for `SKIP_`, `DISABLE_`, `_CHECK`, etc. and found nothing. Workarounds:

- Filter it out of your tail: `docker logs -f lightchain-worker 2>&1 | Select-String -NotMatch "ollama model verification failed"`
- Run an Ollama HTTP proxy that injects a bare `llama3-8b` entry into `/api/tags` responses — way too much yak-shaving for a cosmetic warning.

If this bothers you, open a feature request on the Lightchain GitHub asking them to relax the match (e.g. `strings.TrimSuffix(name, ":latest")` before comparing).

## 3. `worker_ollama_up` stays at 0

**Symptom:** the metric never increments from its initial value, even hours into a running worker:

```text
# HELP worker_ollama_up 1 when the Ollama health-check returned 200, 0 otherwise (including check-itself errors).
worker_ollama_up 0
```

**Cause:** unclear. We confirmed Ollama returns `200 OK` to multiple endpoints (`/`, `/api/tags`, `/api/version`, `/v1/models`) from inside the container, both via `host.docker.internal` and via the explicit IPv4. The metric still stayed at 0 across multiple network configurations.

**Best guess:** the metric is **lazy-updated** — only refreshed when the worker actually tries to dispatch a job to Ollama, not on a continuous timer. So an idle worker shows 0 indefinitely; a busy worker would show 1. We weren't able to confirm this without source access.

**Fix:** don't worry about it. Job processing works fine even when this metric reads 0 (confirmed empirically — a friend's worker received and (partially) processed jobs with `worker_ollama_up=0`). It's a red herring on idle workers.

## 4. No jobs arriving

**Symptom:** `websocket connected to gateway` was logged hours ago, your worker is up, and no `ws_job_received` events have appeared.

**Possible causes, most to least likely:**

### A. The model hash mismatch (issue #1)

Even though jobs aren't visibly failing, the gateway may be **silently de-prioritizing** workers it has previously seen drop a routed job. If you restarted with the wrong `SUPPORTED_MODELS`, you may have failed a job earlier and gotten quarantined for a while. Fix to `SUPPORTED_MODELS=llama3-8b`, restart, and wait.

### B. Mainnet has low job volume right now

Check the JobRegistry for recent activity:

```powershell
. .\scripts\powershell\env.ps1
$head = [int](cast block-number --rpc-url $env:RPC_URL).Trim()
cast logs --address $env:JOB_REGISTRY_ADDRESS --from-block ($head - 2000) --to-block $head --rpc-url $env:RPC_URL | Select-String "blockNumber" | Measure-Object | Select-Object -ExpandProperty Count
```

If this returns ~0, mainnet is genuinely quiet. If it returns dozens, the gateway is choosing other workers.

### C. Cold-start in the scheduler

Brand-new workers commonly sit idle for the first hour or two. The first auto-renew of the gateway JWT (after ~1 hour) sometimes seems to "kick" the scheduler into noticing them.

### D. Your specific worker is being skipped

Check the public dashboard:

> `https://workers.lightchain.ai/worker/<YOUR_WORKER_ADDR>`

If it shows "Offline" or "Jailed", you have a real status issue. Run `.\scripts\powershell\status.ps1` and re-confirm registration + ECDH key match.

**Last-resort fix:** deregister + re-register. Burns ~2 LCAI of gas and recovers your stake, then re-stakes. The fresh `WorkerRegistered` event sometimes re-enrolls you in the scheduler.

```powershell
.\scripts\powershell\deregister.ps1
.\scripts\powershell\07-register.ps1
.\scripts\powershell\stop.ps1
.\scripts\powershell\08-run-worker.ps1 -NoTail
```

## 5. Container restart loop

**Symptom:** `docker inspect lightchain-worker --format '{{.RestartCount}}'` returns a number > 0 and growing.

**Diagnosis:** read the logs **including** previous container instances:

```bash
docker logs lightchain-worker 2>&1 | tail -100
# or, if the most recent instance died too fast:
docker logs --previous lightchain-worker 2>&1
```

**Common causes:**

- `AI_CONFIG_ADDRESS must be a non-zero address` — `resolved.{ps1,env}` is missing or the var wasn't sourced. Rerun Phase 01.
- `WORKER_KEYSTORE_PATH` doesn't exist — your keystore file got moved or you deleted `~/lightchain-worker/keys/eth-keystore/`.
- `error: invalid password` — `WORKER_PASSWORD` in `secrets.{ps1,env}` doesn't match what you used during Phase 04. Either correct the password or re-run Phase 04 with the new password (will refuse if a keystore already exists; delete it first).
- `unsupported chain id` — `CHAIN_ID` doesn't match the network. Mainnet = `9200`, testnet = `8200`.

## 6. Image pull "permission denied"

**Symptom:**

```text
Error response from daemon: Head ".../worker:latest": denied: Permission "artifactregistry.repositories.downloadArtifacts" denied
```

**Cause:** you tried to pull the **private** image. The public worker image lives at:

```text
us-central1-docker.pkg.dev/lightchain/lightchain-mainnet-public-docker/worker:latest
                          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
                          note the "public" in the path
```

Anything without `public` in the repo name is internal-only and won't work from the open internet.

## 7. 403 on genesis or chain-node image

**Symptom:**

```text
AccessDeniedException: 403 <your-email> does not have storage.objects.list access ...
Error: Permission 'artifactregistry.repositories.downloadArtifacts' denied
```

**Cause:** you're running the **chain-node** install (Geth + Lighthouse), not the worker. Those artifacts are in Lightchain's private buckets/registries. Workers do not need any of this — workers use the public worker image and the public RPC.

**Fix:** if you want to earn LCAI, run the worker (this toolkit). Skip the chain-node detour. If you specifically want to run a chain node (validator or self-hosted RPC), you need to ask in Lightchain Discord for IAM access to `roles/storage.objectViewer` on `lightchain-mainnet-backups-lightchain` and `roles/artifactregistry.reader` on `lightchain-mainnet-docker`.

## 8. Docker engine not running

**Symptom:** `docker ps` returns:

```text
error during connect: this error may indicate that the docker daemon is not running:
Get "http://%2F%2F.%2Fpipe%2Fdocker_engine/...": open //./pipe/docker_engine:
The system cannot find the file specified.
```

**Fix:** launch Docker Desktop (Start menu → Docker Desktop). Wait for the whale icon in the system tray to stop animating. On Linux: `sudo systemctl start docker`.

## 9. Windows `host.docker.internal` IPv6-first

**Symptom:** the worker's Ollama health-check stalls / no jobs process at stage 6, even though `curl http://host.docker.internal:11434/api/tags` from inside the container works.

**Diagnosis:**

```powershell
docker exec lightchain-worker getent hosts host.docker.internal
# fdc4:f303:9324::254  host.docker.internal
# (only IPv6 - no IPv4 line)
```

The Go HTTP client in the worker binary tends to grab the first address from the resolver and stick with it. If that's the IPv6 and your Docker Desktop network has IPv6 connectivity issues, the HTTP call hangs.

**Fix:** use the explicit IPv4. Find it with:

```powershell
docker exec lightchain-worker nslookup -type=A host.docker.internal
# Name:    host.docker.internal
# Address: 192.168.65.254
```

Then update `OLLAMA_URL` in `env.ps1` to use that IP:

```powershell
$env:OLLAMA_URL = "http://192.168.65.254:11434"
```

The toolkit defaults to this on Windows. Note that `192.168.65.254` is Docker Desktop's stable host-gateway IP on Windows; it shouldn't change across restarts.

## 10. Foundry `cast` not on PATH

**Symptom:**

```text
cast : The term 'cast' is not recognized as the name of a cmdlet, function, script file, or operable program.
```

**Fix:** either install Foundry per [`docs/installation-windows.md`](./installation-windows.md), or if you already installed it, open a **fresh** terminal window — `PATH` changes only take effect for new processes.

To verify it's on PATH:

```powershell
Get-Command cast
# CommandType  Name      Version  Source
# Application  cast.exe  1.7.1    C:\Users\you\...\foundry\cast.exe
```

## 11. Registration reverts with `Pausable: paused`

**Symptom:** Phase 07's `register` call returns:

```text
Error: server returned an error response: error code 3: execution reverted, data: "0x..."
Pausable: paused / EnforcedPause
```

**Cause:** the protocol's `WorkerRegistry` is paused (usually for a coordinated upgrade or incident response).

**Fix:** wait. Check the [mainnet status page](https://status.mainnet.lightchain.ai) and the Lightchain Discord announcements channel. Don't keep retrying — you'll just burn gas on the revert.

## 12. Registration reverts with `insufficient stake`

**Symptom:**

```text
Error: ... reverted ... insufficient stake
```

**Cause:** the worker wallet balance is < the current `AIConfig.minimumStake()`. This can happen if:

- You funded with less than 50,000 LCAI (the script's pre-flight should have caught this — possibly you set `AMOUNT` too low).
- The minimum stake was raised by governance since you funded.

**Fix:** top up the worker wallet with more LCAI from your funder, then re-run Phase 07:

```powershell
$env:FUNDER_PRIVKEY = "0x..."
.\scripts\powershell\06-fund-worker.ps1 -Amount 1000   # send 1000 more LCAI as a buffer
.\scripts\powershell\07-register.ps1
```

## 13. Hourly WS reconnect

**Symptom:** every hour, on a near-perfect cycle, you see:

```text
INFO reconciler: pass complete  start=N safe_head=M chunks=K added=0
WARN websocket disconnected, reconnecting  error="read: failed to get reader: failed to read frame header: EOF"
INFO websocket connected to gateway
```

**Cause:** likely the gateway's hourly worker liveness sweep — workers whose Redis heartbeats are stale get kicked, and re-auth on the next reconnect. Recovery is automatic and takes < 2 seconds.

**Fix:** ignore unless you see `RestartCount` going up or actual job processing failing. If it bothers you operationally, open a Discord question asking what env vars enable the Redis heartbeat that prevents the kick.

## 14. Stage 6 "connection refused"

**Symptom:**

```text
{"level":"ERROR","msg":"stage 6 failed","error":"connection refused: http://host.docker.internal:11434/api/generate"}
```

**Cause:** Ollama isn't running on the host.

**Fix:**

- Windows: open Ollama from the Start menu, confirm the tray icon is present.
- macOS: `brew services restart ollama`
- Linux: `sudo systemctl restart ollama`

Verify with `Invoke-RestMethod http://127.0.0.1:11434/api/tags` (Windows) or `curl http://127.0.0.1:11434/api/tags` (Mac/Linux).

## 15. Stage 6 "model not found"

**Symptom:**

```text
{"level":"ERROR","msg":"stage 6 failed","error":"model \"llama3-8b\" not found"}
```

**Cause:** the `llama3-8b` Ollama alias is gone. Often happens after an Ollama upgrade, or after manually deleting the model.

**Fix:**

```bash
ollama pull llama3:8b
ollama cp llama3:8b llama3-8b
ollama list   # confirm both 'llama3:8b' and 'llama3-8b:latest' appear
```

## 16. Stage 1 "insufficient funds"

**Symptom:**

```text
{"level":"ERROR","msg":"stage 1 (ack) failed","error":"insufficient funds for gas * price + value"}
```

**Cause:** worker wallet has been swept too aggressively and doesn't have enough LCAI to pay gas for the `ackJob` tx.

**Fix:** top up from your funder. The toolkit's `sweep-rewards` script defaults to leaving 1 LCAI of gas buffer; if you see this error, either bump the buffer next time (`-GasBuffer 5`) or just send a couple LCAI manually:

```powershell
cast send $env:WORKER_ADDR --value 5ether --rpc-url $env:RPC_URL --private-key $env:FUNDER_PRIVKEY
```

The worker will pick the next job successfully after that.

---

## Reporting new issues

If you hit something that isn't here, please [open an issue](https://github.com/your-org/lightchain-worker-toolkit/issues/new/choose) with:

1. The exact log line(s) (paste them as a code block).
2. Your OS + version (`Get-ComputerInfo` on Windows, `uname -a` on Mac/Linux).
3. `docker --version`, `ollama --version`, `cast --version`.
4. What you've tried so far.
5. Whether the issue blocks job processing or is cosmetic.

PRs against this file (with the new symptom → fix) are even better.
