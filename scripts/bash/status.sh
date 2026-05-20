#!/usr/bin/env bash
# Check the on-chain registration status of your worker.
set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"
invoke_worker status
