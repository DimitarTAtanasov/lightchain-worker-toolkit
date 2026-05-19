#!/usr/bin/env bash
# Tail the worker logs filtered to just job-related lines.
set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"
exec docker logs -f --tail=0 "$CONTAINER_NAME" 2>&1 | grep --line-buffered -E "ws_job_received|stage [1-8]|job completed|job failed"
