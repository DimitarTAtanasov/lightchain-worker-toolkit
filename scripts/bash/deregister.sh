#!/usr/bin/env bash
# Deregister the worker and return the 50,000 LCAI stake (minus slashing)
# to the worker wallet.
#
# Usage:
#   ./deregister.sh         # interactive
#   FORCE=1 ./deregister.sh # non-interactive

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

_yellow "About to deregister worker $WORKER_ADDR."
_yellow "Stake will be returned to the worker wallet (after any slashing)."

if [[ "${FORCE:-0}" != "1" ]]; then
  read -rp "Type 'deregister' to confirm: " confirm
  if [[ "$confirm" != "deregister" ]]; then
    _red "Aborted."
    exit 1
  fi
fi

invoke_worker deregister

echo
_green "Deregistered. Stop the container with scripts/bash/stop.sh and then move the LCAI off the worker."
