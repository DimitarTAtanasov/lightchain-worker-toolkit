# Phase 04 - Encrypt the worker private key into a keystore the container can mount.
# Writes a UTC--<timestamp>--<addr> file under $env:KEYS_DIR\eth-keystore.

. (Join-Path $PSScriptRoot "common.ps1")

Assert-Var WORKER_PRIVKEY "Did you run 00-generate-key.ps1?"
Assert-Var WORKER_ADDR    "Did you run 00-generate-key.ps1?"
Assert-Var WORKER_PASSWORD "Set it in scripts\secrets.ps1."

$keystoreDir = Join-Path $env:KEYS_DIR "eth-keystore"
if (Test-Path $keystoreDir) {
    $existing = Get-ChildItem $keystoreDir -File
    if ($existing.Count -gt 0) {
        Write-Host "$keystoreDir already contains keystore(s):" -ForegroundColor Yellow
        $existing | ForEach-Object { Write-Host "  - $($_.Name)" }
        Write-Host "Refusing to import a second key. Delete the existing file(s) if you really want to re-import." -ForegroundColor Red
        exit 1
    }
}

Write-Host "Importing WORKER_PRIVKEY into keystore at $keystoreDir ..." -ForegroundColor Cyan
Write-Host "+ docker run --rm -v $($env:KEYS_DIR):/data --entrypoint /bin/lightchain-worker $env:IMAGE import-key --private-key *** --password *** --output /data/eth-keystore" -ForegroundColor DarkGray
$out = & docker run --rm `
    -v "$($env:KEYS_DIR):/data" `
    --entrypoint /bin/lightchain-worker $env:IMAGE `
    import-key `
    --private-key $env:WORKER_PRIVKEY `
    --password $env:WORKER_PASSWORD `
    --output /data/eth-keystore 2>&1
$out | ForEach-Object { Write-Host $_ }
if ($LASTEXITCODE -ne 0) { throw "import-key failed" }

$reported = ($out | Select-String -Pattern '0x[a-fA-F0-9]{40}' | Select-Object -First 1).Matches.Value
if ($reported -and ($reported.ToLower() -ne $env:WORKER_ADDR.ToLower())) {
    throw "ABORT. Imported address ($reported) does not match WORKER_ADDR ($env:WORKER_ADDR). Wrong key imported."
}

Write-Host ""
Write-Host "Keystore imported. Files:" -ForegroundColor Green
Get-ChildItem $keystoreDir | ForEach-Object { Write-Host "  - $($_.Name)" }
Write-Host "NEXT: scripts\05-generate-ecdh.ps1" -ForegroundColor Yellow
