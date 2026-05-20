# Lightchain Worker - non-secret config. Source this from every script.
# Edit the few values at the top if you switch networks (mainnet <-> testnet).

# ----- Network selection -----
$env:NETWORK = "mainnet"  # "mainnet" or "testnet"

if ($env:NETWORK -eq "mainnet") {
    $env:RPC_URL                = "https://rpc.mainnet.lightchain.ai"
    $env:CHAIN_ID               = "9200"
    $env:BEACON_API_URL         = "https://beacon.mainnet.lightchain.ai"
    $env:WORKER_GATEWAY_URL     = "https://worker-gateway.mainnet.lightchain.ai"
    $env:IMAGE                  = "us-central1-docker.pkg.dev/lightchain/lightchain-mainnet-public-docker/worker:latest"
} else {
    # Testnet values - DOUBLE-CHECK on the workers-testnet.lightchain.ai "Testnet" tab before using.
    $env:RPC_URL                = "https://rpc.testnet.lightchain.ai"
    $env:CHAIN_ID               = "8200"
    $env:BEACON_API_URL         = "https://beacon.testnet.lightchain.ai"
    $env:WORKER_GATEWAY_URL     = "https://worker-gateway.testnet.lightchain.ai"
    $env:IMAGE                  = "us-central1-docker.pkg.dev/lightchain/lightchain-testnet-public-docker/worker:latest"
}

# Genesis predeploy, identical on mainnet and testnet
$env:WORKER_REGISTRY_ADDRESS = "0x0000000000000000000000000000000000001002"

# Models advertised to the gateway. MUST be byte-identical to the on-chain
# registered name, because the worker computes keccak256(name) locally and
# uses that hash to look up incoming jobs (function ModelIDToName in the binary).
# Our registration put "llama3-8b" on-chain (keccak256("llama3-8b") =
# 0xf4a414fa51803433e9197f32cda96d5cb2ac8269c481eb0262fe2dd11f428848, which is
# the model hash the gateway sends in real jobs).
# DO NOT use "llama3-8b:latest" here even though that's what Ollama's /api/tags
# reports - the resulting startup WARN about "missing models" is a benign
# strict-string-match false alarm. Ollama auto-resolves bare names to :latest
# at inference time, so real jobs work fine.
$env:SUPPORTED_MODELS = "llama3-8b"

# URL the worker container uses to reach Ollama on the host. The docs use
# http://host.docker.internal:11434, but on Docker Desktop for Windows that
# hostname resolves IPv6-first (fdc4:...:254). The Go HTTP client in /bin/worker
# tends to lock onto the IPv6 address and the Ollama health-check ends up
# stuck (worker_ollama_up stays at 0). Pinning to the IPv4 address that Docker
# Desktop exposes for the Windows host fixes that.
$env:OLLAMA_URL = "http://host.docker.internal:11434"

# Local paths. The Windows host folder is mounted into the container at /data.
$env:KEYS_DIR = "$env:USERPROFILE\lightchain-worker\keys"

# Worker container name (for docker logs/stop/start)
$env:CONTAINER_NAME = "lightchain-worker"

# AI_CONFIG_ADDRESS and JOB_REGISTRY_ADDRESS get populated by 01-resolve-addresses.ps1
# and persisted to scripts\resolved.ps1. We source that file here if present.
$resolved = Join-Path $PSScriptRoot "resolved.ps1"
if (Test-Path $resolved) { . $resolved }

# Secrets are loaded from scripts\secrets.ps1 (gitignored). See secrets.example.ps1.
$secrets = Join-Path $PSScriptRoot "secrets.ps1"
if (Test-Path $secrets) { . $secrets }

# Make Foundry's cast.exe reachable even in fresh sessions
$foundryDir = (Resolve-Path (Join-Path $PSScriptRoot "..\tools\foundry") -ErrorAction SilentlyContinue)
if ($foundryDir -and ($env:Path -notlike "*$foundryDir*")) {
    $env:Path = "$foundryDir;$env:Path"
}
