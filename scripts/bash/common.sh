#!/usr/bin/env bash
# Shared helpers for Lightchain Worker scripts. Sourced via `source common.sh`.
set -euo pipefail

_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/env.sh"

# Pretty output helpers
_cyan()  { printf '\033[36m%s\033[0m\n' "$*"; }
_green() { printf '\033[32m%s\033[0m\n' "$*"; }
_yellow(){ printf '\033[33m%s\033[0m\n' "$*"; }
_red()   { printf '\033[31m%s\033[0m\n' "$*"; }
_gray()  { printf '\033[90m%s\033[0m\n' "$*"; }

assert_var() {
  local name="$1"
  local hint="${2:-}"
  local value="${!name:-}"
  if [[ -z "$value" ]]; then
    _red "Missing required env var: $name. $hint"
    exit 1
  fi
}

get_keystore_filename() {
  local dir="$KEYS_DIR/eth-keystore"
  if [[ ! -d "$dir" ]]; then
    _red "No eth-keystore directory at $dir. Run 04-import-key.sh first."
    exit 1
  fi
  local first
  first="$(ls -1 "$dir" 2>/dev/null | head -n 1)"
  if [[ -z "$first" ]]; then
    _red "No keystore file found in $dir. Run 04-import-key.sh first."
    exit 1
  fi
  echo "$first"
}

# Run a worker subcommand inside the docker image with the standard env block.
# Args: $1 = subcommand (empty = default entrypoint = sidecar daemon)
#       remaining = extra args appended after the subcommand
# Optional env: EXTRA_RUN_FLAGS (extra docker-run flags BEFORE the image)
#               EXTRA_ENV ("-e K=V" pairs, single string)
#               NO_ENTRYPOINT=1 (don't override entrypoint)
invoke_worker() {
  local subcommand="${1:-}"
  shift || true
  local extra_args=("$@")

  assert_var WORKER_PASSWORD "Set it in scripts/bash/secrets.env (copy from secrets.example.sh)."
  assert_var AI_CONFIG_ADDRESS "Run 01-resolve-addresses.sh first."

  local keystore_file
  keystore_file="$(get_keystore_filename)"

  local args=(run --rm)
  if [[ -n "${EXTRA_RUN_FLAGS:-}" ]]; then
    # shellcheck disable=SC2206
    args+=(${EXTRA_RUN_FLAGS})
  fi

  args+=(
    -v "${KEYS_DIR}:/data"
    -e "WORKER_KEYSTORE_PATH=/data/eth-keystore/${keystore_file}"
    -e "WORKER_KEYSTORE_PASSWORD=${WORKER_PASSWORD}"
    -e "ENCRYPTION_KEYSTORE_PATH=/data/worker-encryption.key"
    -e "RPC_URL=${RPC_URL}"
    -e "CHAIN_ID=${CHAIN_ID}"
    -e "WORKER_REGISTRY_ADDRESS=${WORKER_REGISTRY_ADDRESS}"
    -e "AI_CONFIG_ADDRESS=${AI_CONFIG_ADDRESS}"
    -e "SUPPORTED_MODELS=${SUPPORTED_MODELS}"
  )

  if [[ -n "${JOB_REGISTRY_ADDRESS:-}" ]]; then
    args+=(-e "JOB_REGISTRY_ADDRESS=${JOB_REGISTRY_ADDRESS}")
  fi

  if [[ -n "${EXTRA_ENV:-}" ]]; then
    # shellcheck disable=SC2206
    args+=(${EXTRA_ENV})
  fi

  if [[ "${NO_ENTRYPOINT:-0}" != "1" ]]; then
    args+=(--entrypoint /bin/lightchain-worker)
  fi

  args+=("$IMAGE")
  [[ -n "$subcommand" ]] && args+=("$subcommand")
  [[ ${#extra_args[@]} -gt 0 ]] && args+=("${extra_args[@]}")

  # Redacted debug print
  local debug_args=("${args[@]}")
  local i
  for ((i=0; i<${#debug_args[@]}; i++)); do
    if [[ "${debug_args[$i]}" == WORKER_KEYSTORE_PASSWORD=* ]]; then
      debug_args[$i]="WORKER_KEYSTORE_PASSWORD=***"
    fi
  done
  _gray "+ docker ${debug_args[*]}"

  docker "${args[@]}"
}

set_resolved_var() {
  local name="$1"
  local value="$2"
  local resolved_file="$_SCRIPT_DIR/resolved.env"
  touch "$resolved_file"
  # Remove existing line for this var
  grep -v "^export ${name}=" "$resolved_file" > "${resolved_file}.tmp" 2>/dev/null || true
  mv "${resolved_file}.tmp" "$resolved_file"
  echo "export ${name}=\"${value}\"" >> "$resolved_file"
  export "${name}=${value}"
}

set_secret_var() {
  local name="$1"
  local value="$2"
  local secrets_file="$_SCRIPT_DIR/secrets.env"
  if [[ ! -f "$secrets_file" ]]; then
    _red "scripts/bash/secrets.env not found. Copy secrets.example.sh to secrets.env first."
    exit 1
  fi
  grep -v "^export ${name}=" "$secrets_file" > "${secrets_file}.tmp" 2>/dev/null || true
  mv "${secrets_file}.tmp" "$secrets_file"
  echo "export ${name}=\"${value}\"" >> "$secrets_file"
  chmod 600 "$secrets_file"
  export "${name}=${value}"
}
