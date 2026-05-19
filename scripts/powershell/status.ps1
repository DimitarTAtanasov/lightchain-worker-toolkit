# Check the on-chain registration status of your worker.

. (Join-Path $PSScriptRoot "common.ps1")
Invoke-Worker -Subcommand "status"
