# FAQ

## General

### Is this toolkit official?

No. It's an independent community toolkit. The official documentation is at <https://workers-testnet.lightchain.ai/run-node>. This toolkit automates and extends that flow, with PowerShell support for Windows users and battle-tested fixes for the gotchas we hit in production.

### Mainnet or testnet — which should I start with?

**Testnet first**, if it's your first time. Testnet LCAI comes free from the faucet (<https://lightfaucet.ai/>), so you can practice the full onboarding with zero financial risk. Once you're comfortable, switch `$env:NETWORK = "mainnet"` and follow the same flow with real LCAI.

### How much can I earn?

Depends entirely on:

1. **Network demand**: how many inference requests are coming through the dispatcher.
2. **Worker competition**: how many workers are advertising the same model.
3. **Your throughput**: a 24 GB / 4090 worker can complete a job in ~5-10s; an 8 GB / 3060 might take 30s+.
4. **Job pricing**: set by `AIConfig` and varies by model.

Lightchain hasn't published official earnings numbers. The realistic mental model is: you're providing compute on a competitive market. Treat it like running a small cloud GPU — you'll cover electricity and depreciation if demand is healthy, you might do better, you might do worse.

### What if my GPU is shared with my gaming PC?

It works, but inference jobs will compete with your games for VRAM. The worker has `worker_max_jobs = 2` by default; each inference can use 5-6 GB of VRAM for llama3-8b. On an 8 GB card, that leaves ~2 GB for everything else — your game will probably get stuttery. Either:

- Stop the worker before gaming (`.\scripts\powershell\stop.ps1`)
- Add a `--memory` limit or set Ollama's `OLLAMA_NUM_PARALLEL=1` to leave more headroom
- Use a dedicated mining-style box

## Setup

### Do I need WSL2 on Windows?

**No.** The toolkit's PowerShell scripts run natively. Docker Desktop on Windows uses WSL2 as its backend, so WSL2 gets installed automatically when Docker is installed, but you never need to open a WSL shell.

### Can I run multiple workers on one machine?

Yes — see the [multi-worker section in operations.md](./operations.md#multi-worker-on-one-machine). Each needs its own worker key, keystore directory, and container name. Your GPU's VRAM is the limit — each worker can process `worker_max_jobs` concurrent inferences (default 2), each consuming ~5-6 GB for llama3-8b.

### Can I run the worker on a VPS without a GPU?

Technically yes, practically no. Ollama on CPU does ~2 tokens/sec for llama3-8b, which means a single 512-token job takes ~4 minutes — well over the job deadline. Your worker would fail every job and eventually get slashed.

### What if my internet drops?

The container has `--restart always` and the worker has built-in WS reconnection logic (we observed ~1-second recovery from brief WS disconnects). For longer outages:

- Jobs in flight when the connection drops will fail (the `ack` deadline expires).
- New jobs can't be routed to you while disconnected.
- The gateway will resume routing as soon as the WS reconnects.

If your internet is flaky, expect somewhat lower throughput.

### What ports do I need open?

**Outbound only.** Specifically:

- TCP 443 — TLS to gateway, RPC, beacon
- UDP 53 — DNS

No inbound ports. The worker doesn't accept incoming connections from the public internet.

## Economics

### How long is the 50,000 LCAI stake locked?

Until you call `deregister`. There's no unbonding period — once `deregister` lands, the stake returns to your worker wallet in the same tx (minus any slashing penalties).

### What can get me slashed?

The exact slashing conditions are governed by `AIConfig` and can change over time. As of the current docs, the named conditions are:

- Failing to ack a job within the deadline.
- Returning an inference response that fails verification (incorrect output, expired blob, wrong session key).
- Going offline for prolonged periods while having pending jobs.

The toolkit's automation should prevent the first two (correct env vars, container restart-always). The third is on you — keep Docker + Ollama running.

### How fast do rewards land?

Per-job: rewards are credited to your worker wallet as part of the `completeJob` tx, in the same block. There's no delayed unbonding for rewards.

### Are rewards taxable?

Yes, in most jurisdictions. Talk to a tax professional familiar with crypto. The toolkit's logs and the on-chain explorer make it easy to export your earnings history.

### Does the worker pay gas in LCAI?

Yes. Each job costs you ~0.001 LCAI in gas for the `ack` + `complete` txs combined. The toolkit's `sweep-rewards` script leaves a 1 LCAI gas buffer by default; that's enough for ~1,000 jobs before the buffer needs topping up.

## Operations

### My worker has been idle for an hour — is something wrong?

Probably not. New workers commonly sit idle for the first hour or two as the gateway scheduler picks them up. Check:

1. `docker ps --filter name=lightchain-worker` shows `Up`
2. `.\scripts\powershell\status.ps1` shows REGISTERED + matching ECDH keys
3. Logs show `websocket connected to gateway`

If all three are good, just wait. If after ~3-4 hours you still have no jobs and other workers visibly are getting them (check JobRegistry events), see [troubleshooting issue #4](./troubleshooting.md#4-no-jobs-arriving).

### Can I switch from a small model to a bigger one?

To add new models (without losing the old):

```bash
docker run --rm \
  -v ~/lightchain-worker/keys:/data \
  -e WORKER_KEYSTORE_PATH=... \
  ... rest of env ... \
  -e SUPPORTED_MODELS=llama3-8b,llama3:70b \
  --entrypoint /bin/lightchain-worker $IMAGE \
  add-models
```

(Both bare names, comma-separated. The worker computes their hashes and adds them on-chain.)

To remove a model: the CLI doesn't currently expose a `remove-models` subcommand. Deregister and re-register with the smaller set.

### How do I move my worker to a new machine?

1. Stop the container on the old machine: `.\scripts\powershell\stop.ps1`
2. Copy `~/lightchain-worker/keys/` to the new machine.
3. Copy `scripts/{powershell,bash}/secrets.{ps1,env}` to the new machine.
4. Run Phase 08 (and only Phase 08) on the new machine: `.\scripts\powershell\08-run-worker.ps1 -NoTail`

No re-registration needed — the on-chain state is keyed to the worker address, which travels with the keys.

### What happens if I lose `WORKER_PRIVKEY` and `WORKER_PASSWORD`?

You lose access to the 50,000 LCAI stake and any unsweep rewards in the worker wallet. There is no recovery. Treat your `secrets.{ps1,env}` like the seed phrase of a wallet holding 50,000+ LCAI — because it is one.

If you have the keystore file but only forgot the password, brute force is computationally infeasible (default scrypt parameters take ~1 sec/attempt on a modern CPU; an 8-char alphanumeric password = ~62^8 = 218 trillion attempts = ~7 million CPU-years).

Backup recommendations:

- Keep an encrypted copy of `secrets.{ps1,env}` in 1Password / Bitwarden / a hardware-encrypted USB.
- Keep an encrypted copy of `~/lightchain-worker/keys/` in the same place.

## Protocol

### What does keccak256 of my model name look like?

```powershell
cast keccak "llama3-8b"
# 0xf4a414fa51803433e9197f32cda96d5cb2ac8269c481eb0262fe2dd11f428848
```

This is the `bytes32 modelId` that flows through the JobRegistry, gets matched against your worker's registered model hashes, and is what your worker uses to look up the local Ollama model. Spell errors here are silent and devastating — see [troubleshooting issue #1](./troubleshooting.md#1-model-hash-mismatch-stage-5-failure).

### Why does the worker need a Beacon API URL?

Lightchain uses EIP-4844 blobs for prompts and responses (rather than calldata) to make on-chain inference cheap. The worker fetches prompt blobs and submits response blobs through the beacon API. If `BEACON_API_URL` is wrong, jobs fail at stage 2 (`fetch_blob`) or stage 8 (`submit_blob`).

### What's the difference between the Worker Gateway and the Dispatcher?

|                | Worker Gateway                                 | Dispatcher                                                    |
| -------------- | ---------------------------------------------- | ------------------------------------------------------------- |
| Protocol       | WebSocket                                      | HTTPS / REST                                                  |
| Talks to       | Workers (push jobs)                            | Requesters (accept inference requests)                        |
| Purpose        | Schedules + load-balances jobs to live workers | Front-door for inference clients; creates JobRegistry entries |
| Worker env var | `WORKER_GATEWAY_URL`                           | (not used by worker)                                          |

You only interact with the Dispatcher if you're building an *inference client* (sending prompts to the network). For running a worker, you only need the gateway.

### Are there worker rewards just for being online, or only per job?

Per-job. There's no passive staking yield — your stake is a slashable performance bond, not a yield-bearing position. To earn LCAI, you have to actually process jobs.

## Contributing

### Found a bug. Where do I report it?

[Open an issue](../../../issues/new/choose) on the repo. Include the troubleshooting checklist details — see [troubleshooting.md § Reporting new issues](./troubleshooting.md#reporting-new-issues).

### Can I add support for X (new OS, new model, new GPU vendor)?

PRs welcome. See [`CONTRIBUTING.md`](../CONTRIBUTING.md). The two main extension points:

- **New model**: just add it to `SUPPORTED_MODELS` (comma-separated). Make sure your machine can actually run it and the name matches what's registered on-chain.
- **New OS**: copy the closest installation doc (linux for ARM, macos for BSD, etc.), adapt the install commands, submit a PR.
