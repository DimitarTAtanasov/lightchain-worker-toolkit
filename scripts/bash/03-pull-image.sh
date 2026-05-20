#!/usr/bin/env bash
# Phase 03 - Pull the worker Docker image.

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

_cyan "Pulling $IMAGE ..."
docker pull "$IMAGE"

echo
_green "Image pulled."
_yellow "NEXT: scripts/bash/04-import-key.sh"
