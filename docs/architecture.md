# Architecture

How a Lightchain worker fits into the protocol, and what the long-running container is actually doing.

## High-level data flow

```mermaid
sequenceDiagram
    autonumber
    participant U as Requester (user)
    participant D as Dispatcher
    participant JR as JobRegistry<br/>(on-chain)
    participant GW as Worker Gateway
    participant W as Your Worker<br/>(this container)
    participant O as Ollama<br/>(on host GPU)
    participant B as Beacon API<br/>(EIP-4844 blobs)

    U->>D: POST /infer { model, prompt }
    D->>B: publish prompt blob
    D->>JR: createJob(modelHash, blobHash, sessionId)
    JR-->>GW: emit JobCreated event
    GW->>W: WS push: { jobId, modelHash, blobHash }
    Note over W: stage 1 - ack on-chain
    W->>JR: ackJob(jobId)
    Note over W: stages 2-4 - fetch blob, derive session key, decrypt
    W->>B: GET blob by hash
    W->>JR: read session pubkey
    Note over W: stage 5 - resolve model<br/>(keccak256(name) lookup)
    W->>W: hashToName[modelHash] -> "llama3-8b"
    Note over W: stage 6 - inference
    W->>O: POST /api/generate { model, prompt }
    O-->>W: completion
    Note over W: stages 7-8 - publish + submit blob
    W->>B: publish response blob
    W->>JR: completeJob(jobId, responseBlobHash)
    JR-->>U: response retrievable via dispatcher
```

## Component glossary

| Component                                              | What it is                                                                                                                                                                   | Where it runs                         |
| ------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------- |
| **Lightchain L1**                                      | EVM-compatible PoS chain. Mainnet chain ID `9200`, testnet `8200`.                                                                                                           | Lightchain Foundation                 |
| **WorkerRegistry** (`0x...001002`)                     | Genesis predeploy. Holds stake, ECDH pubkey, and the list of supported model hashes per worker.                                                                              | On-chain                              |
| **AIConfig** (proxy)                                   | Holds protocol params (min stake, slashing rates, supported model whitelist). Read via `WorkerRegistry.aiConfig()`.                                                          | On-chain, upgradeable                 |
| **JobRegistry** (proxy)                                | Records each job's lifecycle (created → acked → completed). Read via `WorkerRegistry.jobRegistry()`.                                                                         | On-chain, upgradeable                 |
| **Beacon API**                                         | EIP-4844 blob storage. Prompts and responses are stored as blobs to keep on-chain calldata cheap.                                                                            | Lightchain-hosted                     |
| **Worker Gateway**                                     | WebSocket-based scheduler that pushes jobs to live workers. Tracks worker liveness (some combination of WS pings, on-chain registration, and Redis heartbeats).              | Lightchain-hosted                     |
| **Dispatcher**                                         | HTTP/REST front door for inference requests. Creates jobs in JobRegistry on behalf of requesters.                                                                            | Lightchain-hosted                     |
| **Worker sidecar** (`/bin/worker` in the image)        | Long-running Go daemon. Maintains WS to gateway, processes assigned jobs through 8 stages, runs a reconciler for stale jobs, exposes Prometheus metrics on `127.0.0.1:9101`. | **Your machine**, Docker container    |
| **Worker CLI** (`/bin/lightchain-worker` in the image) | One-shot subcommands: `import-key`, `keygen`, `register`, `add-models`, `deregister`, `status`, `balance`, `withdraw`, `release`.                                            | **Your machine**, Docker container    |
| **Ollama**                                             | Local LLM runtime. Worker calls `POST /api/generate` over HTTP on the host's `:11434`.                                                                                       | **Your machine**, native (not Docker) |

## The 8 stages of job processing

Every job logged by the worker walks through these stages. The stage names below match what you'll see in `docker logs`.

| Stage | Name            | What happens                                                                                                                                            | Failure modes                                                                                                                                |
| ----- | --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| 1     | `ack`           | Send `ackJob(jobId)` on-chain. Tells the registry you've started work and locks you to a deadline.                                                      | Insufficient gas, RPC down, nonce stuck                                                                                                      |
| 2     | `fetch_blob`    | Pull the prompt blob from the Beacon API by hash.                                                                                                       | Beacon API unreachable, blob expired                                                                                                         |
| 3     | `session_key`   | Derive the per-session ECDH key from the session registry on-chain.                                                                                     | Session not found, ECDH curve mismatch                                                                                                       |
| 4     | `decrypt`       | Decrypt the prompt blob with the session key.                                                                                                           | Wrong key, malformed ciphertext                                                                                                              |
| 5     | `resolve_model` | Look up the on-chain `modelHash` (32-byte `keccak256(name)`) in the worker's local hash→name map (derived from `SUPPORTED_MODELS`).                     | **Local `SUPPORTED_MODELS` doesn't match on-chain registered name.** This is the #1 gotcha — see [troubleshooting.md](./troubleshooting.md). |
| 6     | `inference`     | Call `POST http://OLLAMA_URL/api/generate { model, prompt, stream:false }`. This is where the GPU does actual work — seconds to minutes for llama3-8b.  | Ollama down, model missing, OOM, context too long                                                                                            |
| 7     | `publish`       | Push the response to Redis (best-effort; on-chain blob is authoritative).                                                                               | Marked non-fatal — failure increments `worker_redis_publish_failures_total`                                                                  |
| 8     | `submit_blob`   | Submit the response blob via `completeJob(jobId, responseBlobHash)`.                                                                                    | Insufficient gas, deadline expired, on-chain reverted                                                                                        |

Successful completion logs `job completed` with `payoutWei` and credits the reward to the worker wallet.

## What runs where (yours vs Lightchain's)

```text
+--------------------- Your machine ---------------------+
|                                                        |
|  Docker container (lightchain-worker)                  |
|    +--- WS conn to GW -----> worker-gateway (TLS:443)  |
|    +--- HTTPS -----------> chain RPC          (TLS:443)|
|    +--- HTTPS -----------> beacon API         (TLS:443)|
|    +--- HTTP -------------> Ollama (host)    (:11434)  |
|                                                        |
|  Ollama (native, not Docker)                           |
|    +--- /api/generate, /api/tags, /api/show            |
|    +--- model file storage (~/.ollama/models)          |
|    +--- GPU access (NVIDIA driver / Metal)             |
|                                                        |
|  Keys folder (~/lightchain-worker/keys)                |
|    +--- eth-keystore/UTC--...    (encrypted privkey)   |
|    +--- worker-encryption.key    (ECDH keypair)        |
|    +--- session-keys.enc         (session cache)       |
+--------------------------------------------------------+

+----- Lightchain Foundation ---------+
|                                     |
|  Chain RPC, archive RPC             |
|  Beacon API (blob retention)        |
|  Worker Gateway (WS scheduler)      |
|  Dispatcher (REST front door)       |
|  Status page                        |
|  Block explorer, faucet, etc.       |
|                                     |
|  Smart contracts (mainnet):         |
|    WorkerRegistry  0x..001002       |
|    AIConfig        0x24D11533...    |
|    JobRegistry     0xfB15F902...    |
|    Treasury, Governor, Timelock     |
+-------------------------------------+
```

## Two on-chain identities, one wallet

A common confusion when first registering: the **stake** and the **rewards** both live in / interact with the same worker wallet address, but they're held differently.

| Position    | Where the LCAI sits                                                        | Move-able?                                                                                         |
| ----------- | -------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| **Stake**   | Locked inside `WorkerRegistry` contract, attributed to your worker address | No, until you call `deregister`. Returns to the worker wallet then.                                |
| **Rewards** | Sit directly in the worker wallet's balance                                | Yes, immediately. Sweep them to a cold wallet with `sweep-rewards`.                                |
| **Gas**     | Sits in the worker wallet's balance                                        | Yes, but the worker needs ~tiny amounts per job for `ack` and `complete` txs. Don't sweep to zero. |

The toolkit's [`sweep-rewards`](../scripts/powershell/sweep-rewards.ps1) script knows to leave a default 1 LCAI gas buffer behind.

## Why two binaries in one image?

The docker image contains:

- `/bin/lightchain-worker` — short-lived CLI. Used for one-shot subcommands like `import-key`, `register`, `status`, `deregister`. The toolkit's `02-prepare-ollama` through `07-register` scripts invoke this.
- `/bin/worker` — long-running sidecar daemon. This is what runs detached in the container we start at Phase 08. It maintains the WS connection, processes jobs, and exposes metrics.

`docker run … --entrypoint /bin/lightchain-worker <subcommand>` runs the CLI.
`docker run -d …` (no entrypoint override) runs the sidecar.

The toolkit's `common.{ps1,sh}` `Invoke-Worker` helper toggles between the two via the `-NoEntrypoint` / `NO_ENTRYPOINT=1` flag.

## Metrics endpoint

The sidecar exposes Prometheus metrics at `127.0.0.1:9101/metrics` **inside the container**. They are not exposed to the host by default. To scrape them, either:

- `docker exec lightchain-worker wget -qO- http://127.0.0.1:9101/metrics`
- Add `-p 127.0.0.1:9101:9101` to the `docker run` command and scrape locally.

Notable gauges and counters:

| Metric                                              | What it means                                                                                                             |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `worker_active_jobs`                                | In-flight job count.                                                                                                      |
| `worker_max_jobs`                                   | Max concurrent jobs (defaults to 2).                                                                                      |
| `worker_ollama_up`                                  | 1 if the periodic Ollama health-check returned 200, 0 otherwise. **Often stays 0 on idle workers — see troubleshooting.** |
| `worker_heartbeat_last_emit_timestamp_seconds`      | Unix ts of the last successful heartbeat write to Redis. **Stays 0 if Redis isn't configured.**                           |
| `worker_release_pending`                            | Jobs awaiting on-chain release in the local store.                                                                        |
| `worker_release_released_total`                     | Cumulative jobs successfully released.                                                                                    |
| `worker_release_reconcile_last_block`               | Highest block scanned by the release reconciler.                                                                          |
| `worker_subpool_inflight{class="blob"\|"legacy"}`   | Pending tx broadcasts in the subpool coordinator.                                                                         |
| `worker_stuck_nonce_tracked`                        | Nonces stuck in mempool.                                                                                                  |
| `worker_redis_publish_failures_total`               | Stage 7 PUBLISH failures (non-fatal).                                                                                     |

See [`docs/troubleshooting.md`](./troubleshooting.md) for what to do when these numbers look wrong.
