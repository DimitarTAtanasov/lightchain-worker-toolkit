# Phase 08 - Run the long-running worker sidecar in detached mode.
# Tail the logs and look for:
#   - "registration validated"
#   - "authenticated with worker-gateway"
#   - "websocket connected"
#
# Usage:
#   .\scripts\08-run-worker.ps1            # start + tail logs (Ctrl+C detaches)
#   .\scripts\08-run-worker.ps1 -NoTail    # start only, don't tail

param([switch]$NoTail)

. (Join-Path $PSScriptRoot "common.ps1")

# If a container with the same name already exists, remove it first
$existing = & docker ps -a --filter "name=^$env:CONTAINER_NAME$" --format "{{.ID}}"
if ($existing) {
    Write-Host "Removing existing container $env:CONTAINER_NAME ($existing)" -ForegroundColor Yellow
    & docker rm -f $env:CONTAINER_NAME | Out-Null
}

Write-Host "Starting worker sidecar ..." -ForegroundColor Cyan

$keystoreFile = Get-KeystoreFileName

# Compose the docker run. We use individual -e flags rather than --env-file
# so values with special characters don't need escaping.
$dockerArgs = @(
    "run", "-d", "--restart", "always",
    "--user", "root",
    "--name", $env:CONTAINER_NAME,
    "--add-host=host.docker.internal:host-gateway",
    "-v", "$($env:KEYS_DIR):/data",
    "-e", "WORKER_KEYSTORE_PATH=/data/eth-keystore/$keystoreFile",
    "-e", "WORKER_KEYSTORE_PASSWORD=$env:WORKER_PASSWORD",
    "-e", "ENCRYPTION_KEYSTORE_PATH=/data/worker-encryption.key",
    "-e", "RPC_URL=$env:RPC_URL",
    "-e", "CHAIN_ID=$env:CHAIN_ID",
    "-e", "WORKER_REGISTRY_ADDRESS=$env:WORKER_REGISTRY_ADDRESS",
    "-e", "AI_CONFIG_ADDRESS=$env:AI_CONFIG_ADDRESS",
    "-e", "JOB_REGISTRY_ADDRESS=$env:JOB_REGISTRY_ADDRESS",
    "-e", "SUPPORTED_MODELS=$env:SUPPORTED_MODELS",
    "-e", "OLLAMA_URL=$env:OLLAMA_URL",
    "-e", "BEACON_API_URL=$env:BEACON_API_URL",
    "-e", "BLOB_MODE=beacon",
    "-e", "SESSION_KEY_FILE=/data/session-keys.enc",
    "-e", "WORKER_GATEWAY_URL=$env:WORKER_GATEWAY_URL"
)
if ($env:WORKER_DEBUG -eq "1") {
    $dockerArgs += @("-e", "DEBUG=true", "-e", "LOG_FORMAT=text")
}
$dockerArgs += $env:IMAGE

& docker @dockerArgs
if ($LASTEXITCODE -ne 0) { throw "docker run failed" }

Write-Host ""
Write-Host "Container started detached as '$env:CONTAINER_NAME'." -ForegroundColor Green
if ($NoTail) {
    Write-Host "Tail later with:  docker logs -f $env:CONTAINER_NAME" -ForegroundColor Cyan
} else {
    Write-Host "Tailing logs (Ctrl+C to detach - the container keeps running)..." -ForegroundColor Green
    Write-Host "Look for: registration validated, authenticated with worker-gateway, websocket connected." -ForegroundColor Cyan
    & docker logs -f $env:CONTAINER_NAME
}
