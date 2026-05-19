# Phase 01 - Resolve AI_CONFIG_ADDRESS and JOB_REGISTRY_ADDRESS from the
# predeployed WorkerRegistry on the selected network.
#
# Persists both to scripts\resolved.ps1 so subsequent scripts pick them up.

. (Join-Path $PSScriptRoot "common.ps1")

Write-Host "Resolving from WorkerRegistry $env:WORKER_REGISTRY_ADDRESS on $env:NETWORK ($env:RPC_URL)..." -ForegroundColor Cyan

$aiConfig = (& cast call $env:WORKER_REGISTRY_ADDRESS "aiConfig()(address)" --rpc-url $env:RPC_URL).Trim()
if (-not $aiConfig -or $aiConfig -notmatch "^0x[a-fA-F0-9]{40}$") {
    throw "Failed to read aiConfig() from WorkerRegistry. Got: $aiConfig"
}

$jobRegistry = (& cast call $env:WORKER_REGISTRY_ADDRESS "jobRegistry()(address)" --rpc-url $env:RPC_URL).Trim()
if (-not $jobRegistry -or $jobRegistry -notmatch "^0x[a-fA-F0-9]{40}$") {
    throw "Failed to read jobRegistry() from WorkerRegistry. Got: $jobRegistry"
}

Set-ResolvedVar -Name "AI_CONFIG_ADDRESS"    -Value $aiConfig
Set-ResolvedVar -Name "JOB_REGISTRY_ADDRESS" -Value $jobRegistry

Write-Host "AI_CONFIG_ADDRESS    = $aiConfig" -ForegroundColor Green
Write-Host "JOB_REGISTRY_ADDRESS = $jobRegistry" -ForegroundColor Green
Write-Host ""
Write-Host "Saved to scripts\resolved.ps1." -ForegroundColor Green
Write-Host "NEXT: scripts\02-prepare-ollama.ps1" -ForegroundColor Yellow
