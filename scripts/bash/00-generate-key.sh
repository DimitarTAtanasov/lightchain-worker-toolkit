#!/usr/bin/env bash
# Phase 00 - Generate a fresh worker key.
#
# Creates a brand-new Ethereum key, stores it in scripts/bash/secrets.env, and
# sanity-checks that the private key derives back to the printed address.
#
# Run this ONCE. Re-running refuses to overwrite an existing WORKER_PRIVKEY.

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

secrets_file="$_SCRIPT_DIR/secrets.env"
if [[ ! -f "$secrets_file" ]]; then
  _yellow "Creating secrets.env from secrets.example.sh (edit it after this script finishes)"
  cp "$_SCRIPT_DIR/secrets.example.sh" "$secrets_file"
  chmod 600 "$secrets_file"
fi
# shellcheck source=/dev/null
source "$secrets_file"

if [[ -n "${WORKER_PRIVKEY:-}" && "$WORKER_PRIVKEY" != *your-* && -n "${WORKER_ADDR:-}" ]]; then
  _red "WORKER_PRIVKEY already set (${WORKER_ADDR}). Refusing to overwrite."
  _red "If you really want a new key, remove the lines from scripts/bash/secrets.env and rerun."
  exit 1
fi

_cyan "Generating fresh worker key with cast wallet new..."
raw="$(cast wallet new)"
echo "$raw"

addr="$(echo "$raw" | awk '/^Address:/ {print $2}')"
privkey="$(echo "$raw" | awk '/^Private key:/ {print $3}')"

if [[ -z "$addr" || -z "$privkey" ]]; then
  _red "Could not parse address/privkey from 'cast wallet new' output."
  exit 1
fi

derived="$(cast wallet address --private-key "$privkey")"
if [[ "$derived" != "$addr" ]]; then
  _red "Sanity check FAILED. Address derived from privkey ($derived) != printed address ($addr)."
  exit 1
fi

set_secret_var "WORKER_ADDR"    "$addr"
set_secret_var "WORKER_PRIVKEY" "$privkey"

echo
_green "Saved WORKER_ADDR and WORKER_PRIVKEY to scripts/bash/secrets.env"
_green "WORKER_ADDR: $addr"
echo
_yellow "NEXT: Open scripts/bash/secrets.env and set WORKER_PASSWORD + FUNDER_PRIVKEY."
_yellow "      Then run scripts/bash/01-resolve-addresses.sh."
