#!/usr/bin/env bash
# Phase 01 - Resolve AI_CONFIG_ADDRESS and JOB_REGISTRY_ADDRESS from the
# predeployed WorkerRegistry on the selected network.
#
# Persists both to scripts/bash/resolved.env so subsequent scripts pick them up.

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

_cyan "Resolving from WorkerRegistry $WORKER_REGISTRY_ADDRESS on $NETWORK ($RPC_URL)..."

ai_config="$(cast call "$WORKER_REGISTRY_ADDRESS" "aiConfig()(address)" --rpc-url "$RPC_URL" | tr -d '[:space:]')"
job_registry="$(cast call "$WORKER_REGISTRY_ADDRESS" "jobRegistry()(address)" --rpc-url "$RPC_URL" | tr -d '[:space:]')"

if [[ ! "$ai_config" =~ ^0x[a-fA-F0-9]{40}$ ]]; then
  _red "Failed to read aiConfig() from WorkerRegistry. Got: $ai_config"
  exit 1
fi
if [[ ! "$job_registry" =~ ^0x[a-fA-F0-9]{40}$ ]]; then
  _red "Failed to read jobRegistry() from WorkerRegistry. Got: $job_registry"
  exit 1
fi

set_resolved_var "AI_CONFIG_ADDRESS"    "$ai_config"
set_resolved_var "JOB_REGISTRY_ADDRESS" "$job_registry"

_green "AI_CONFIG_ADDRESS    = $ai_config"
_green "JOB_REGISTRY_ADDRESS = $job_registry"
echo
_green "Saved to scripts/bash/resolved.env."
_yellow "NEXT: scripts/bash/02-prepare-ollama.sh"
