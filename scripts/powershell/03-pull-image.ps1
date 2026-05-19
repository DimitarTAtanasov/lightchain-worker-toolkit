# Phase 03 - Pull the worker Docker image. Same image is reused for every subcommand.

. (Join-Path $PSScriptRoot "common.ps1")

Write-Host "Pulling $env:IMAGE ..." -ForegroundColor Cyan
& docker pull $env:IMAGE
if ($LASTEXITCODE -ne 0) { throw "docker pull failed" }

Write-Host ""
Write-Host "Image pulled." -ForegroundColor Green
Write-Host "NEXT: scripts\04-import-key.ps1" -ForegroundColor Yellow
