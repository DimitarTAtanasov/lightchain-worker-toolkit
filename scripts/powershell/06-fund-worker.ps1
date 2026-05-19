# Phase 06 - Send LCAI from your funder wallet to the worker address.
# Default amount: 50,005 LCAI (50,000 stake + ~5 LCAI gas buffer).
#
# Usage:
#   .\scripts\06-fund-worker.ps1            # sends 50,005 LCAI
#   .\scripts\06-fund-worker.ps1 -Amount 50005  # explicit

param(
    [int]$Amount = 50005
)

. (Join-Path $PSScriptRoot "common.ps1")

Assert-Var WORKER_ADDR "Run 00-generate-key.ps1 first."

# Prefer $env:FUNDER_PRIVKEY if already set in the session; otherwise prompt
# securely so the key never has to be written to disk in secrets.ps1.
if (-not $env:FUNDER_PRIVKEY -or $env:FUNDER_PRIVKEY -like "*your-*" -or $env:FUNDER_PRIVKEY -eq "0x") {
    Write-Host "FUNDER_PRIVKEY is not set in this session." -ForegroundColor Yellow
    $secure = Read-Host "Paste funder private key (input hidden, 0x... format)" -AsSecureString
    $env:FUNDER_PRIVKEY = [System.Net.NetworkCredential]::new("", $secure).Password
}

if ($env:FUNDER_PRIVKEY -notmatch "^0x[a-fA-F0-9]{64}$") {
    throw "FUNDER_PRIVKEY does not look like a valid 0x-prefixed 32-byte hex key."
}

$funderAddr = (& cast wallet address --private-key $env:FUNDER_PRIVKEY).Trim()
if ($funderAddr.ToLower() -eq $env:WORKER_ADDR.ToLower()) {
    throw "ABORT. FUNDER_PRIVKEY belongs to the same address as WORKER_ADDR. They must be different keys."
}

Write-Host "Funder:     $funderAddr"
Write-Host "Worker:     $env:WORKER_ADDR"
Write-Host "RPC:        $env:RPC_URL"
Write-Host "Sending:    $Amount LCAI" -ForegroundColor Cyan

$funderBalanceWei = (& cast balance $funderAddr --rpc-url $env:RPC_URL).Trim()
$funderBalanceLcai = [decimal]$funderBalanceWei / 1e18
Write-Host ("Funder balance before: {0:N4} LCAI" -f $funderBalanceLcai)
if ($funderBalanceLcai -lt ($Amount + 1)) {
    throw "Funder has only $funderBalanceLcai LCAI but needs $($Amount + 1)+ to cover send + gas. Top up first."
}

Write-Host ""
Write-Host "About to send $Amount LCAI from $funderAddr -> $env:WORKER_ADDR" -ForegroundColor Yellow
$confirm = Read-Host "Type 'send' to confirm"
if ($confirm -ne "send") {
    Write-Host "Aborted." -ForegroundColor Red
    exit 1
}

& cast send $env:WORKER_ADDR `
    --value "${Amount}ether" `
    --rpc-url $env:RPC_URL `
    --private-key $env:FUNDER_PRIVKEY
if ($LASTEXITCODE -ne 0) { throw "cast send failed" }

$workerBalanceWei = (& cast balance $env:WORKER_ADDR --rpc-url $env:RPC_URL).Trim()
$workerBalanceLcai = [decimal]$workerBalanceWei / 1e18
Write-Host ""
Write-Host ("Worker balance: {0:N4} LCAI" -f $workerBalanceLcai) -ForegroundColor Green
Write-Host "NEXT: scripts\07-register.ps1" -ForegroundColor Yellow
