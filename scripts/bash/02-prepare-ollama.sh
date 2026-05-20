#!/usr/bin/env bash
# Phase 02 - Make sure Ollama is running and has llama3:8b + the llama3-8b alias.

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

_cyan "Checking Ollama is reachable on 127.0.0.1:11434..."
if ! curl -sf --max-time 5 http://127.0.0.1:11434/api/tags > /dev/null; then
  _red "Could not reach http://127.0.0.1:11434/api/tags."
  _red "Make sure Ollama is installed and running (ollama serve &)."
  exit 1
fi
_green "Ollama is up. Installed models:"
curl -s http://127.0.0.1:11434/api/tags | tr ',' '\n' | grep -oE '"name":"[^"]+"' | sed 's/^/  /' || true

if ! curl -s http://127.0.0.1:11434/api/tags | grep -q '"llama3:8b"'; then
  _cyan "Pulling llama3:8b ..."
  ollama pull llama3:8b
else
  _green "llama3:8b already pulled."
fi

if ! curl -s http://127.0.0.1:11434/api/tags | grep -q '"llama3-8b:latest"'; then
  _cyan "Aliasing llama3:8b -> llama3-8b ..."
  ollama cp llama3:8b llama3-8b
else
  _green "Alias llama3-8b already exists."
fi

echo
_green "Ollama is ready. SUPPORTED_MODELS=$SUPPORTED_MODELS will resolve."
_yellow "NEXT: scripts/bash/03-pull-image.sh (or skip if you already pulled it)."
