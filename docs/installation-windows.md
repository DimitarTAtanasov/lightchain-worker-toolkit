# Installation - Windows

Tested on **Windows 11** (build 26200, PowerShell 5.1+). Should work identically on Windows 10 22H2.

## Required software

| Tool                | Version             | Purpose                                                  | Install                                                                             |
| ------------------- | ------------------- | -------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| **Docker Desktop**  | ≥ 4.30              | Runs the worker container                                | `winget install --id Docker.DockerDesktop --exact`                                  |
| **Ollama**          | ≥ 0.5               | Local LLM runtime                                        | `winget install --id Ollama.Ollama --exact`                                         |
| **Foundry (cast)**  | ≥ 1.7.1             | EVM wallet ops, contract reads, on-chain sends           | Download from [foundry-rs releases](https://github.com/foundry-rs/foundry/releases) |
| **WSL2** (optional) | latest              | Only needed if you prefer Bash over PowerShell           | `wsl --install` (built into Windows 10/11)                                          |

## One-shot installer

From an **admin** PowerShell window:

```powershell
# 1. Docker Desktop (will prompt UAC, ~700 MB, ~2 min)
winget install --id Docker.DockerDesktop --exact --accept-source-agreements --accept-package-agreements

# 2. Ollama (~2 GB, ~3 min - includes CUDA runtime)
winget install --id Ollama.Ollama --exact --accept-source-agreements --accept-package-agreements

# 3. Foundry (Windows binaries, ~180 MB)
$url = "https://github.com/foundry-rs/foundry/releases/download/v1.7.1/foundry_v1.7.1_win32_amd64.zip"
$dir = "$PWD\tools\foundry"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
Invoke-WebRequest -Uri $url -OutFile "$dir\foundry.zip" -UseBasicParsing
Expand-Archive -Path "$dir\foundry.zip" -DestinationPath $dir -Force
Remove-Item "$dir\foundry.zip"

# 4. Add Foundry to your PATH (permanent, user-scope)
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath -notlike "*$dir*") {
    [Environment]::SetEnvironmentVariable("Path", "$userPath;$dir", "User")
    Write-Host "Added Foundry to user PATH - restart your terminal to pick it up."
}
```

## Post-install verification

Open a **fresh** PowerShell window (so PATH is reloaded) and run:

```powershell
docker --version          # Docker version 29.x or newer
docker ps                  # should return an empty table (proves engine is up)
ollama --version           # ollama version is 0.5.x or newer
ollama list                # may be empty - that's fine
cast --version             # cast Version: 1.7.1 or newer
```

If `docker ps` errors with `failed to connect to the docker API`, Docker Desktop hasn't finished starting. Launch it from the Start menu and wait for the whale icon in your system tray to stop animating.

If `cast` isn't found, open a fresh PowerShell window — the PATH change only takes effect for new processes.

## GPU verification

```powershell
nvidia-smi
```

Should show your GPU, total VRAM, driver version, and CUDA version. You need **≥ 8 GB VRAM** for llama3-8b at Q4 quantization. Common cards that work:

- RTX 3060 (12 GB) ✓
- RTX 3060 Ti (8 GB) ✓ (tight)
- RTX 3070 (8 GB) ✓ (tight)
- RTX 4060 Ti (8/16 GB) ✓
- RTX 4070 (12 GB) ✓
- RTX 4080 / 4090 (16/24 GB) ✓ — comfortable
- RTX 5060 Ti (8/16 GB) ✓
- A4000 / A5000 / A6000 / L4 / A10 / A100 ✓

Cards with < 8 GB VRAM will fail to load llama3-8b. Cards without CUDA support will fall back to CPU and be too slow to be competitive.

## Windows-specific gotchas

### Docker Desktop auto-start

Set Docker Desktop to start at sign-in so your worker survives reboots:

> Docker Desktop → Settings → General → check **"Start Docker Desktop when you sign in to your computer"**

The worker container itself uses `--restart always`, so once Docker is up, the container will be too.

### Ollama auto-start

The Ollama Windows installer creates a tray app that auto-starts at login. Verify it's running with:

```powershell
Get-Process ollama, "ollama app" -ErrorAction SilentlyContinue
Invoke-RestMethod http://127.0.0.1:11434/api/tags
```

### `host.docker.internal` IPv6-first quirk

On Docker Desktop for Windows, `host.docker.internal` often resolves IPv6-first (`fdc4:f303:9324::254` or similar). Some Go HTTP clients (including the worker's Ollama health check) can stall waiting for the IPv6 path to time out before retrying IPv4.

The toolkit defaults `OLLAMA_URL` to the explicit IPv4 `http://192.168.65.254:11434` on Windows for this reason. If your Docker Desktop assigns a different IP, find it with:

```powershell
docker run --rm --add-host=host.docker.internal:host-gateway curlimages/curl:latest nslookup -type=A host.docker.internal
```

And update `$env:OLLAMA_URL` in [`scripts/powershell/env.ps1`](../scripts/powershell/env.ps1).

### Long paths in keystore mounts

If your username has spaces, the default `$env:USERPROFILE\lightchain-worker\keys` path will have spaces (e.g. `C:\Users\John Smith\lightchain-worker\keys`). Docker volume mounts handle this, but the toolkit always wraps the `-v` arg properly. If you customize, **always quote** the full `-v "${env:KEYS_DIR}:/data"` string in PowerShell.

## Next steps

You're ready. Continue with [`docs/onboarding.md`](./onboarding.md).
