#!/usr/bin/env bash
# Lightchain Worker - non-secret config. Source this from every script.
# Edit the few values at the top if you switch networks (mainnet <-> testnet).
set -euo pipefail

# ----- Network selection -----
export NETWORK="${NETWORK:-mainnet}"   # "mainnet" or "testnet"

if [[ "$NETWORK" == "mainnet" ]]; then
  export RPC_URL="https://rpc.mainnet.lightchain.ai"
  export CHAIN_ID="9200"
  export BEACON_API_URL="https://beacon.mainnet.lightchain.ai"
  export WORKER_GATEWAY_URL="https://worker-gateway.mainnet.lightchain.ai"
  export IMAGE="us-central1-docker.pkg.dev/lightchain/lightchain-mainnet-public-docker/worker:latest"
else
  # Testnet values - DOUBLE-CHECK on the workers-testnet.lightchain.ai
  # "Testnet" tab before using.
  export RPC_URL="https://rpc.testnet.lightchain.ai"
  export CHAIN_ID="8200"
  export BEACON_API_URL="https://beacon.testnet.lightchain.ai"
  export WORKER_GATEWAY_URL="https://worker-gateway.testnet.lightchain.ai"
  export IMAGE="us-central1-docker.pkg.dev/lightchain/lightchain-testnet-public-docker/worker:latest"
fi

# Genesis predeploy, identical on mainnet and testnet
export WORKER_REGISTRY_ADDRESS="0x0000000000000000000000000000000000001002"

# Models advertised to the gateway. MUST be byte-identical to the on-chain
# registered name, because the worker computes keccak256(name) locally and
# uses that hash to look up incoming jobs (function ModelIDToName in the binary).
# DO NOT use "llama3-8b:latest" here - the resulting startup WARN about
# "missing models" is a benign strict-string-match false alarm. Ollama
# auto-resolves bare names to :latest at inference time.
export SUPPORTED_MODELS="${SUPPORTED_MODELS:-llama3-8b}"

# URL the worker container uses to reach Ollama on the host.
# On Linux: 127.0.0.1 works with --network host, or host-gateway via --add-host.
# On macOS Docker Desktop: host.docker.internal:11434 works out of the box.
# On Windows Docker Desktop: host.docker.internal resolves IPv6-first which
# can hang Go's HTTP client; we use the explicit IPv4 in env.ps1.
export OLLAMA_URL="${OLLAMA_URL:-http://host.docker.internal:11434}"

# Local paths. The host folder is mounted into the container at /data.
export KEYS_DIR="${KEYS_DIR:-${HOME}/lightchain-worker/keys}"

# Worker container name (for docker logs/stop/start)
export CONTAINER_NAME="${CONTAINER_NAME:-lightchain-worker}"

# AI_CONFIG_ADDRESS and JOB_REGISTRY_ADDRESS get populated by 01-resolve-addresses.sh
# and persisted to scripts/bash/resolved.env. We source that file here if present.
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
if [[ -f "$_SCRIPT_DIR/resolved.env" ]]; then
  # shellcheck source=/dev/null
  source "$_SCRIPT_DIR/resolved.env"
fi

# Secrets are loaded from scripts/bash/secrets.env (gitignored).
if [[ -f "$_SCRIPT_DIR/secrets.env" ]]; then
  # shellcheck source=/dev/null
  source "$_SCRIPT_DIR/secrets.env"
fi
