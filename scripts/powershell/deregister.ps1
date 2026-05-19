# Deregister the worker and return the 50,000 LCAI stake (minus slashing) to
# the worker wallet. After this completes, transfer the LCAI to your designated
# wallet with cast send or a UI wallet.
#
# This DOES NOT stop the sidecar container - run scripts\stop.ps1 separately.

. (Join-Path $PSScriptRoot "common.ps1")

Write-Host "About to deregister worker $env:WORKER_ADDR." -ForegroundColor Yellow
Write-Host "Stake will be returned to the worker wallet (after any slashing)." -ForegroundColor Yellow
$confirm = Read-Host "Type 'deregister' to confirm"
if ($confirm -ne "deregister") {
    Write-Host "Aborted." -ForegroundColor Red
    exit 1
}

Invoke-Worker -Subcommand "deregister"
if ($LASTEXITCODE -ne 0) { throw "deregister failed" }

Write-Host ""
Write-Host "Deregistered. Stop the container with scripts\stop.ps1 and then move the LCAI off the worker." -ForegroundColor Green
