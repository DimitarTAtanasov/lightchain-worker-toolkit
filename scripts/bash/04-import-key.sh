#!/usr/bin/env bash
# Phase 04 - Encrypt the worker private key into a keystore the container can mount.

set -euo pipefail
_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
source "$_SCRIPT_DIR/common.sh"

assert_var WORKER_PRIVKEY  "Did you run 00-generate-key.sh?"
assert_var WORKER_ADDR     "Did you run 00-generate-key.sh?"
assert_var WORKER_PASSWORD "Set it in scripts/bash/secrets.env."

keystore_dir="$KEYS_DIR/eth-keystore"
mkdir -p "$keystore_dir"

if [[ -n "$(ls -A "$keystore_dir" 2>/dev/null)" ]]; then
  _yellow "$keystore_dir already contains keystore(s):"
  ls -1 "$keystore_dir" | sed 's/^/  - /'
  _red "Refusing to import a second key. Delete the existing file(s) if you really want to re-import."
  exit 1
fi

_cyan "Importing WORKER_PRIVKEY into keystore at $keystore_dir ..."
_gray "+ docker run --rm -v ${KEYS_DIR}:/data --entrypoint /bin/lightchain-worker $IMAGE import-key --private-key *** --password *** --output /data/eth-keystore"

out="$(docker run --rm \
  -v "${KEYS_DIR}:/data" \
  --entrypoint /bin/lightchain-worker "$IMAGE" \
  import-key \
  --private-key "$WORKER_PRIVKEY" \
  --password "$WORKER_PASSWORD" \
  --output /data/eth-keystore 2>&1)"
echo "$out"

reported="$(echo "$out" | grep -oE '0x[a-fA-F0-9]{40}' | head -1 || true)"
if [[ -n "$reported" && "${reported,,}" != "${WORKER_ADDR,,}" ]]; then
  _red "ABORT. Imported address ($reported) does not match WORKER_ADDR ($WORKER_ADDR). Wrong key imported."
  exit 1
fi

echo
_green "Keystore imported. Files:"
ls -1 "$keystore_dir" | sed 's/^/  - /'
_yellow "NEXT: scripts/bash/05-generate-ecdh.sh"
