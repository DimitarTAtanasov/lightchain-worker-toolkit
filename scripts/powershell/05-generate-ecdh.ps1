# Phase 05 - Generate the ECDH encryption keypair the worker advertises on-chain.
# Persists to /data/worker-encryption.key inside the container, which is your
# $env:KEYS_DIR\worker-encryption.key on the host.

. (Join-Path $PSScriptRoot "common.ps1")

$encFile = Join-Path $env:KEYS_DIR "worker-encryption.key"
if (Test-Path $encFile) {
    Write-Host "worker-encryption.key already exists at $encFile. Skipping keygen." -ForegroundColor Yellow
    Write-Host "Delete that file first if you really want to regenerate (and then re-register)." -ForegroundColor Yellow
    exit 0
}

Write-Host "Generating ECDH encryption key ..." -ForegroundColor Cyan
Invoke-Worker -Subcommand "keygen"
if ($LASTEXITCODE -ne 0) { throw "keygen failed" }

Write-Host ""
Write-Host "ECDH key generated at $encFile." -ForegroundColor Green
Write-Host "NEXT: scripts\06-fund-worker.ps1" -ForegroundColor Yellow
