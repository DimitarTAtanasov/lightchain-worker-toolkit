# Sweep accumulated rewards from the worker wallet to a destination wallet
# (typically your funder or a cold wallet). Leaves a small gas buffer so the
# worker can keep paying for per-job ack/complete txs.
#
# Usage:
#   .\scripts\sweep-rewards.ps1 -To 0xYourColdWallet
#   .\scripts\sweep-rewards.ps1 -To 0xYourColdWallet -GasBuffer 2

param(
    [Parameter(Mandatory=$true)][string]$To,
    [decimal]$GasBuffer = 1
)

. (Join-Path $PSScriptRoot "common.ps1")

Assert-Var WORKER_PRIVKEY
Assert-Var WORKER_ADDR

if ($To -notmatch "^0x[a-fA-F0-9]{40}$") {
    throw "Invalid destination address: $To"
}

$balWei  = (& cast balance $env:WORKER_ADDR --rpc-url $env:RPC_URL).Trim()
$balLcai = [decimal]$balWei / 1e18
Write-Host ("Worker balance:  {0:N6} LCAI" -f $balLcai)

# Stake is locked in the registry contract and is NOT part of the worker wallet
# balance once registered, so sweeping the full balance (minus gas buffer) is safe.
$sweep = [decimal]([math]::Floor(($balLcai - $GasBuffer) * 1e6) / 1e6)
if ($sweep -le 0) {
    Write-Host "Nothing to sweep (balance $balLcai LCAI <= gas buffer $GasBuffer LCAI)." -ForegroundColor Yellow
    exit 0
}

Write-Host ("Sweeping:        {0:N6} LCAI -> $To" -f $sweep) -ForegroundColor Cyan
Write-Host ("Leaving behind:  {0:N6} LCAI" -f $GasBuffer)

$confirm = Read-Host "Type 'sweep' to confirm"
if ($confirm -ne "sweep") {
    Write-Host "Aborted." -ForegroundColor Red
    exit 1
}

& cast send $To `
    --value "${sweep}ether" `
    --rpc-url $env:RPC_URL `
    --private-key $env:WORKER_PRIVKEY
if ($LASTEXITCODE -ne 0) { throw "sweep failed" }

$newBal = [decimal](& cast balance $env:WORKER_ADDR --rpc-url $env:RPC_URL).Trim() / 1e18
Write-Host ("Worker balance after sweep: {0:N6} LCAI" -f $newBal) -ForegroundColor Green
