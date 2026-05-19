# Stop and remove the running worker container.
# Keystore + encryption key stay on disk, registration + stake stay on-chain.
# Re-run scripts\08-run-worker.ps1 to come back online.

. (Join-Path $PSScriptRoot "common.ps1")

$running = & docker ps -a --filter "name=^$env:CONTAINER_NAME$" --format "{{.ID}}"
if (-not $running) {
    Write-Host "No container named $env:CONTAINER_NAME found." -ForegroundColor Yellow
    exit 0
}
& docker stop $env:CONTAINER_NAME
& docker rm $env:CONTAINER_NAME
Write-Host "Stopped and removed $env:CONTAINER_NAME." -ForegroundColor Green
