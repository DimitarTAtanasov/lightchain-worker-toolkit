# Lightchain Worker - SECRETS. Copy this file to secrets.ps1 and fill in.
#
# WARNING:
#   - secrets.ps1 must NEVER be committed or shared.
#   - The 00-generate-key.ps1 script writes WORKER_ADDR and WORKER_PRIVKEY here
#     after creating a fresh key for you. Do not edit those by hand.
#   - You set WORKER_PASSWORD and FUNDER_PRIVKEY yourself.

# Worker keystore password. Used to encrypt the worker private key inside the
# container's eth-keystore. Pick a strong random string. Required for every
# phase 04+ command.
$env:WORKER_PASSWORD = "<set-a-strong-password-here>"

# Funder wallet private key. Holds 50,001+ LCAI and is used ONLY in 06-fund-worker.ps1
# to send LCAI to the freshly generated worker address. Never reuse this for the worker.
$env:FUNDER_PRIVKEY = "0x<your-funder-private-key>"

# Worker address + private key. Filled in by 00-generate-key.ps1 - do not pre-populate.
# $env:WORKER_ADDR    = "0x..."
# $env:WORKER_PRIVKEY = "0x..."
