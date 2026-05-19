# Phase 07 - Register the worker on-chain. Stakes 50,000 LCAI (auto-pulled
# from AIConfig), publishes the ECDH pubkey, and adds llama3-8b to supported models.
#
# Usage:
#   .\scripts\07-register.ps1            # prompts for 'register' confirmation
#   .\scripts\07-register.ps1 -Force     # skip confirmation (non-interactive)

param([switch]$Force)

. (Join-Path $PSScriptRoot "common.ps1")

Write-Host "Pre-flight checks ..." -ForegroundColor Cyan
$workerBalanceWei  = (& cast balance $env:WORKER_ADDR --rpc-url $env:RPC_URL).Trim()
$workerBalanceLcai = [decimal]$workerBalanceWei / 1e18
Write-Host ("  Worker balance: {0:N4} LCAI" -f $workerBalanceLcai)
if ($workerBalanceLcai -lt 50001) {
    throw "Worker has less than 50,001 LCAI. Run 06-fund-worker.ps1 first."
}

Write-Host ""
Write-Host "About to STAKE 50,000 LCAI from $env:WORKER_ADDR by calling register." -ForegroundColor Yellow
Write-Host "This is an on-chain transaction. The stake is locked until you deregister." -ForegroundColor Yellow
if (-not $Force) {
    $confirm = Read-Host "Type 'register' to confirm"
    if ($confirm -ne "register") {
        Write-Host "Aborted." -ForegroundColor Red
        exit 1
    }
} else {
    Write-Host "(-Force given, skipping confirmation)" -ForegroundColor Yellow
}

Invoke-Worker -Subcommand "register"
if ($LASTEXITCODE -ne 0) { throw "register failed" }

Write-Host ""
Write-Host "Registration submitted. Run scripts\status.ps1 to verify." -ForegroundColor Green
Write-Host "NEXT: scripts\08-run-worker.ps1" -ForegroundColor Yellow
