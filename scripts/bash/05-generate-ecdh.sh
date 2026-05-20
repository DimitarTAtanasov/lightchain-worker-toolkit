#!/usr/bin/env bash
# Phase 05 - Generate the ECDH encryption keypair the worker advertises on-chain.

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

enc_file="$KEYS_DIR/worker-encryption.key"
if [[ -f "$enc_file" ]]; then
  _yellow "worker-encryption.key already exists at $enc_file. Skipping keygen."
  _yellow "Delete that file first if you really want to regenerate (and then re-register)."
  exit 0
fi

_cyan "Generating ECDH encryption key ..."
invoke_worker keygen

echo
_green "ECDH key generated at $enc_file."
_yellow "NEXT: scripts/bash/06-fund-worker.sh"
