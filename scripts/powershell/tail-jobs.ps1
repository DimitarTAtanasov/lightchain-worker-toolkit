# Tail the worker logs filtered to just job-related lines.
# PowerShell equivalent of: docker logs -f --tail=0 lightchain-worker | grep -E "ws_job_received|stage [1-8]|job completed|job failed"

. (Join-Path $PSScriptRoot "common.ps1")
& docker logs -f --tail=0 $env:CONTAINER_NAME 2>&1 | Where-Object {
    $_ -match "ws_job_received|stage [1-8]|job completed|job failed"
}
