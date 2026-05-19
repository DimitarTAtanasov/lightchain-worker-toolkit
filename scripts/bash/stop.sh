#!/usr/bin/env bash
# Stop and remove the running worker container.
# Keystore + encryption key stay on disk. Registration + stake stay on-chain.
# Re-run scripts/bash/08-run-worker.sh to come back online.

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

if [[ -z "$(docker ps -a --filter "name=^${CONTAINER_NAME}$" --format '{{.ID}}')" ]]; then
  _yellow "No container named $CONTAINER_NAME found."
  exit 0
fi
docker stop "$CONTAINER_NAME"
docker rm "$CONTAINER_NAME"
_green "Stopped and removed $CONTAINER_NAME."
