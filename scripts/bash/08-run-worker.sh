#!/usr/bin/env bash
# Phase 08 - Run the long-running worker sidecar in detached mode.
#
# Usage:
#   ./08-run-worker.sh            # start + tail logs (Ctrl+C detaches)
#   ./08-run-worker.sh --no-tail  # start only, don't tail
#   WORKER_DEBUG=1 ./08-run-worker.sh  # add -e DEBUG=true for verbose logs

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

NO_TAIL=0
if [[ "${1:-}" == "--no-tail" ]]; then
  NO_TAIL=1
fi

# Remove existing container with same name
if [[ -n "$(docker ps -a --filter "name=^${CONTAINER_NAME}$" --format '{{.ID}}')" ]]; then
  _yellow "Removing existing container $CONTAINER_NAME"
  docker rm -f "$CONTAINER_NAME" > /dev/null
fi

_cyan "Starting worker sidecar ..."
keystore_file="$(get_keystore_filename)"

docker_args=(
  run -d --restart always
  --user root
  --name "$CONTAINER_NAME"
  --add-host=host.docker.internal:host-gateway
  -v "${KEYS_DIR}:/data"
  -e "WORKER_KEYSTORE_PATH=/data/eth-keystore/${keystore_file}"
  -e "WORKER_KEYSTORE_PASSWORD=${WORKER_PASSWORD}"
  -e "ENCRYPTION_KEYSTORE_PATH=/data/worker-encryption.key"
  -e "RPC_URL=${RPC_URL}"
  -e "CHAIN_ID=${CHAIN_ID}"
  -e "WORKER_REGISTRY_ADDRESS=${WORKER_REGISTRY_ADDRESS}"
  -e "AI_CONFIG_ADDRESS=${AI_CONFIG_ADDRESS}"
  -e "JOB_REGISTRY_ADDRESS=${JOB_REGISTRY_ADDRESS}"
  -e "SUPPORTED_MODELS=${SUPPORTED_MODELS}"
  -e "OLLAMA_URL=${OLLAMA_URL}"
  -e "BEACON_API_URL=${BEACON_API_URL}"
  -e "BLOB_MODE=beacon"
  -e "SESSION_KEY_FILE=/data/session-keys.enc"
  -e "WORKER_GATEWAY_URL=${WORKER_GATEWAY_URL}"
)

if [[ "${WORKER_DEBUG:-0}" == "1" ]]; then
  docker_args+=(-e "DEBUG=true" -e "LOG_FORMAT=text")
fi

docker_args+=("$IMAGE")

docker "${docker_args[@]}"

echo
_green "Container started detached as '$CONTAINER_NAME'."
if [[ "$NO_TAIL" == "1" ]]; then
  _cyan "Tail later with:  docker logs -f $CONTAINER_NAME"
else
  _green "Tailing logs (Ctrl+C to detach - the container keeps running)..."
  _cyan "Look for: registration validated, authenticated with worker-gateway, websocket connected."
  exec docker logs -f "$CONTAINER_NAME"
fi
