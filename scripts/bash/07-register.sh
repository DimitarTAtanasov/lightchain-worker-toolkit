#!/usr/bin/env bash
# Phase 07 - Register the worker on-chain. Stakes 50,000 LCAI (auto-pulled
# from AIConfig), publishes the ECDH pubkey, and adds llama3-8b to supported models.
#
# Usage:
#   ./07-register.sh         # prompts for 'register' confirmation
#   FORCE=1 ./07-register.sh # skip confirmation (non-interactive)

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

_cyan "Pre-flight checks ..."
worker_balance_wei="$(cast balance "$WORKER_ADDR" --rpc-url "$RPC_URL")"
worker_balance_lcai="$(awk -v w="$worker_balance_wei" 'BEGIN {printf "%.4f", w/1e18}')"
echo "  Worker balance: $worker_balance_lcai LCAI"

if awk -v b="$worker_balance_lcai" 'BEGIN { exit !(b < 50001) }'; then
  _red "Worker has less than 50,001 LCAI. Run 06-fund-worker.sh first."
  exit 1
fi

echo
_yellow "About to STAKE 50,000 LCAI from $WORKER_ADDR by calling register."
_yellow "This is an on-chain transaction. The stake is locked until you deregister."
if [[ "${FORCE:-0}" != "1" ]]; then
  read -rp "Type 'register' to confirm: " confirm
  if [[ "$confirm" != "register" ]]; then
    _red "Aborted."
    exit 1
  fi
fi

invoke_worker register

echo
_green "Registration submitted. Run scripts/bash/status.sh to verify."
_yellow "NEXT: scripts/bash/08-run-worker.sh"
