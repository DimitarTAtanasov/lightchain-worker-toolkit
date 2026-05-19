#!/usr/bin/env bash
# Lightchain Worker - SECRETS. Copy this file to secrets.env and fill in.
#
# WARNING:
#   - secrets.env must NEVER be committed or shared.
#   - The 00-generate-key.sh script writes WORKER_ADDR and WORKER_PRIVKEY here
#     after creating a fresh key for you. Do not edit those by hand.
#   - You set WORKER_PASSWORD and FUNDER_PRIVKEY yourself.
#   - File should be chmod 600 (00-generate-key.sh sets this for you).

# Worker keystore password. Used to encrypt the worker private key inside the
# container's eth-keystore. Pick a strong random string. Required for every
# phase 04+ command.
export WORKER_PASSWORD="<set-a-strong-password-here>"

# Funder wallet private key. Holds 50,001+ LCAI and is used ONLY in
# 06-fund-worker.sh to send LCAI to the freshly generated worker address.
# Never reuse this for the worker. For best security, leave this blank in the
# file and instead `export FUNDER_PRIVKEY=0x...` in your shell session just
# before running 06-fund-worker.sh - the script will use the env var.
export FUNDER_PRIVKEY=""

# Worker address + private key. Filled in by 00-generate-key.sh - do not pre-populate.
# export WORKER_ADDR=0x...
# export WORKER_PRIVKEY=0x...
