# Phase 02 - Make sure Ollama is running, has llama3:8b, and exposes it as 'llama3-8b'.

. (Join-Path $PSScriptRoot "common.ps1")

Write-Host "Checking Ollama is reachable..." -ForegroundColor Cyan
try {
    $tags = Invoke-RestMethod -Uri "http://127.0.0.1:11434/api/tags" -Method GET -TimeoutSec 5
    Write-Host "Ollama is up. Currently installed models:" -ForegroundColor Green
    $tags.models | ForEach-Object { Write-Host "  - $($_.name)  ($([math]::Round($_.size/1GB,2)) GB)" }
} catch {
    Write-Host "Could not reach http://127.0.0.1:11434. Make sure the Ollama tray app is running." -ForegroundColor Red
    throw
}

if (-not ($tags.models.name -contains "llama3:8b")) {
    Write-Host "Pulling llama3:8b ..." -ForegroundColor Cyan
    & ollama pull llama3:8b
    if ($LASTEXITCODE -ne 0) { throw "ollama pull failed" }
} else {
    Write-Host "llama3:8b already pulled." -ForegroundColor Green
}

$tags = Invoke-RestMethod -Uri "http://127.0.0.1:11434/api/tags" -Method GET -TimeoutSec 5
if (-not ($tags.models.name -contains "llama3-8b:latest")) {
    Write-Host "Aliasing llama3:8b -> llama3-8b ..." -ForegroundColor Cyan
    & ollama cp llama3:8b llama3-8b
    if ($LASTEXITCODE -ne 0) { throw "ollama cp failed" }
} else {
    Write-Host "Alias llama3-8b already exists." -ForegroundColor Green
}

Write-Host ""
Write-Host "Ollama is ready. SUPPORTED_MODELS=$env:SUPPORTED_MODELS will resolve." -ForegroundColor Green
Write-Host "NEXT: scripts\03-pull-image.ps1 (or skip if you already pulled it)." -ForegroundColor Yellow
