#!/usr/bin/env bash
# Sweep accumulated rewards from the worker wallet to a destination wallet
# (typically your funder or a cold wallet). Leaves a small gas buffer.
#
# Usage:
#   ./sweep-rewards.sh 0xYourColdWallet
#   ./sweep-rewards.sh 0xYourColdWallet 2     # 2 LCAI buffer instead of default 1

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

TO="${1:-}"
GAS_BUFFER="${2:-1}"

if [[ -z "$TO" ]]; then
  _red "Usage: $0 <destination-address> [gas-buffer-lcai]"
  exit 1
fi
if [[ ! "$TO" =~ ^0x[a-fA-F0-9]{40}$ ]]; then
  _red "Invalid destination address: $TO"
  exit 1
fi

assert_var WORKER_PRIVKEY
assert_var WORKER_ADDR

bal_wei="$(cast balance "$WORKER_ADDR" --rpc-url "$RPC_URL")"
bal_lcai="$(awk -v w="$bal_wei" 'BEGIN {printf "%.6f", w/1e18}')"
echo "Worker balance:  $bal_lcai LCAI"

sweep="$(awk -v b="$bal_lcai" -v g="$GAS_BUFFER" 'BEGIN {printf "%.6f", (b > g) ? b - g : 0}')"
if awk -v s="$sweep" 'BEGIN { exit !(s <= 0) }'; then
  _yellow "Nothing to sweep (balance $bal_lcai LCAI <= gas buffer $GAS_BUFFER LCAI)."
  exit 0
fi

_cyan "Sweeping:        $sweep LCAI -> $TO"
echo "Leaving behind:  $GAS_BUFFER LCAI"

if [[ "${FORCE:-0}" != "1" ]]; then
  read -rp "Type 'sweep' to confirm: " confirm
  if [[ "$confirm" != "sweep" ]]; then
    _red "Aborted."
    exit 1
  fi
fi

cast send "$TO" \
  --value "${sweep}ether" \
  --rpc-url "$RPC_URL" \
  --private-key "$WORKER_PRIVKEY"

new_bal_wei="$(cast balance "$WORKER_ADDR" --rpc-url "$RPC_URL")"
new_bal_lcai="$(awk -v w="$new_bal_wei" 'BEGIN {printf "%.6f", w/1e18}')"
_green "Worker balance after sweep: $new_bal_lcai LCAI"
