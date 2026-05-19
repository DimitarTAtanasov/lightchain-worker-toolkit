# Phase 00 - Generate a fresh worker key.
#
# Creates a brand-new Ethereum key, stores it in scripts\secrets.ps1, and sanity-
# checks that the private key derives back to the printed address.
#
# Run this ONCE. Re-running will refuse to overwrite an existing $env:WORKER_PRIVKEY.

. (Join-Path $PSScriptRoot "common.ps1")

$secretsFile = Join-Path $PSScriptRoot "secrets.ps1"
if (-not (Test-Path $secretsFile)) {
    Write-Host "Copying secrets.example.ps1 -> secrets.ps1 (edit it after this script finishes)" -ForegroundColor Yellow
    Copy-Item (Join-Path $PSScriptRoot "secrets.example.ps1") $secretsFile
}
. $secretsFile

if ($env:WORKER_PRIVKEY -and $env:WORKER_PRIVKEY -notlike "*your-*" -and $env:WORKER_ADDR) {
    Write-Host "WORKER_PRIVKEY already set ($env:WORKER_ADDR). Refusing to overwrite." -ForegroundColor Red
    Write-Host "If you really want a new key, remove the lines from scripts\secrets.ps1 and rerun." -ForegroundColor Red
    exit 1
}

Write-Host "Generating fresh worker key with cast wallet new..." -ForegroundColor Cyan
$raw = & cast wallet new 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host $raw -ForegroundColor Red
    throw "cast wallet new failed"
}
$raw | ForEach-Object { Write-Host $_ }

$addr    = ($raw | Select-String -Pattern '^Address:\s+(\S+)').Matches.Groups[1].Value
$privkey = ($raw | Select-String -Pattern '^Private key:\s+(\S+)').Matches.Groups[1].Value
if (-not $addr -or -not $privkey) {
    throw "Could not parse address/privkey from 'cast wallet new' output."
}

$derived = (& cast wallet address --private-key $privkey).Trim()
if ($derived -ne $addr) {
    throw "Sanity check FAILED. Address derived from privkey ($derived) != printed address ($addr)."
}

Set-SecretVar -Name "WORKER_ADDR"    -Value $addr
Set-SecretVar -Name "WORKER_PRIVKEY" -Value $privkey

Write-Host ""
Write-Host "Saved WORKER_ADDR and WORKER_PRIVKEY to scripts\secrets.ps1" -ForegroundColor Green
Write-Host "WORKER_ADDR: $addr" -ForegroundColor Green
Write-Host ""
Write-Host "NEXT: Open scripts\secrets.ps1 and set WORKER_PASSWORD + FUNDER_PRIVKEY." -ForegroundColor Yellow
Write-Host "      Then run scripts\01-resolve-addresses.ps1." -ForegroundColor Yellow
