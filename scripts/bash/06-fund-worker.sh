#!/usr/bin/env bash
# Phase 06 - Send LCAI from your funder wallet to the worker address.
# Default amount: 50,005 LCAI (50,000 stake + ~5 LCAI gas buffer).
#
# Usage:
#   ./06-fund-worker.sh                # sends 50,005 LCAI
#   ./06-fund-worker.sh 50010          # send a different amount
#   AMOUNT=50010 ./06-fund-worker.sh   # same, via env
#   FORCE=1 ./06-fund-worker.sh        # skip the typed confirmation

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

AMOUNT="${1:-${AMOUNT:-50005}}"

assert_var WORKER_ADDR "Run 00-generate-key.sh first."

# Prefer FUNDER_PRIVKEY from env; prompt if missing.
if [[ -z "${FUNDER_PRIVKEY:-}" || "$FUNDER_PRIVKEY" == *your-* || "$FUNDER_PRIVKEY" == "0x" ]]; then
  _yellow "FUNDER_PRIVKEY is not set in this session."
  read -rsp "Paste funder private key (input hidden, 0x... format): " FUNDER_PRIVKEY
  echo
fi

if [[ ! "$FUNDER_PRIVKEY" =~ ^0x[a-fA-F0-9]{64}$ ]]; then
  _red "FUNDER_PRIVKEY does not look like a valid 0x-prefixed 32-byte hex key."
  exit 1
fi

funder_addr="$(cast wallet address --private-key "$FUNDER_PRIVKEY")"
if [[ "${funder_addr,,}" == "${WORKER_ADDR,,}" ]]; then
  _red "ABORT. FUNDER_PRIVKEY belongs to the same address as WORKER_ADDR. They must be different keys."
  exit 1
fi

echo "Funder:     $funder_addr"
echo "Worker:     $WORKER_ADDR"
echo "RPC:        $RPC_URL"
_cyan "Sending:    $AMOUNT LCAI"

funder_balance_wei="$(cast balance "$funder_addr" --rpc-url "$RPC_URL")"
funder_balance_lcai="$(awk -v w="$funder_balance_wei" 'BEGIN {printf "%.4f", w/1e18}')"
echo "Funder balance before: $funder_balance_lcai LCAI"

if awk -v b="$funder_balance_lcai" -v a="$AMOUNT" 'BEGIN { exit !(b < a + 1) }'; then
  _red "Funder has only $funder_balance_lcai LCAI but needs $((AMOUNT + 1))+ to cover send + gas. Top up first."
  exit 1
fi

echo
_yellow "About to send $AMOUNT LCAI from $funder_addr -> $WORKER_ADDR"
if [[ "${FORCE:-0}" != "1" ]]; then
  read -rp "Type 'send' to confirm: " confirm
  if [[ "$confirm" != "send" ]]; then
    _red "Aborted."
    exit 1
  fi
fi

cast send "$WORKER_ADDR" \
  --value "${AMOUNT}ether" \
  --rpc-url "$RPC_URL" \
  --private-key "$FUNDER_PRIVKEY"

worker_balance_wei="$(cast balance "$WORKER_ADDR" --rpc-url "$RPC_URL")"
worker_balance_lcai="$(awk -v w="$worker_balance_wei" 'BEGIN {printf "%.4f", w/1e18}')"
echo
_green "Worker balance: $worker_balance_lcai LCAI"
_yellow "NEXT: scripts/bash/07-register.sh"
