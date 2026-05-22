# Installation - macOS

Tested on **macOS 14 Sonoma** (M2 Pro). Should work identically on macOS 13+ on Apple Silicon and Intel.

## A note on Apple Silicon GPUs

Apple Silicon (M1/M2/M3/M4) does **not** have CUDA — Ollama uses Metal acceleration instead, which is automatic and fast. **Performance comparison for llama3-8b inference (rough):**

| Hardware              | Tokens/sec  | Job time (typical) |
| --------------------- | ----------- | ------------------ |
| M1 8 GB               | ~10         | very slow          |
| M1 Pro / M2 8 GB      | ~20         | borderline         |
| M2 Pro 16 GB          | ~30-40      | usable             |
| M3 Max / M4 Max       | ~70-90      | comfortable        |
| RTX 3060 (CUDA, 12GB) | ~80         | comfortable        |
| RTX 4070 (CUDA, 12GB) | ~120        | competitive        |

If you're on an 8 GB Mac, you can run the worker but expect to lose timeouts on some jobs. **16 GB unified memory** is the practical floor for competitive throughput.

## Required software

| Tool               | Version | Purpose                              | Install                                                     |
| ------------------ | ------- | ------------------------------------ | ----------------------------------------------------------- |
| **Docker Desktop** | ≥ 4.30  | Runs the worker container            | `brew install --cask docker`                                |
| **Ollama**         | ≥ 0.5   | Local LLM runtime                    | `brew install ollama`                                       |
| **Foundry (cast)** | ≥ 1.7.1 | EVM wallet ops, contract reads       | `curl -L https://foundry.paradigm.xyz \| bash && foundryup` |
| **Bash**           | ≥ 4.0   | Required for several scripts         | `brew install bash`                                         |

## Install steps

```bash
# Homebrew (skip if already installed)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Docker Desktop
brew install --cask docker
open -a Docker             # launch and accept license on first run

# Ollama (native, uses Metal)
brew install ollama
brew services start ollama # starts it as a background service that auto-launches

# Foundry
curl -L https://foundry.paradigm.xyz | bash
~/.foundry/bin/foundryup
echo 'export PATH="$HOME/.foundry/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc

# Modern bash (macOS ships bash 3.2; several scripts use bash 4+ syntax)
brew install bash
echo 'export PATH="/opt/homebrew/bin:$PATH"' >> ~/.zshrc   # Apple Silicon
# On Intel Macs use: echo 'export PATH="/usr/local/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

## Post-install verification

```bash
docker --version          # Docker version 27.x or newer
docker ps                  # should return an empty table
ollama --version
ollama list                # may be empty
cast --version             # cast Version: 1.7.1 or newer
bash --version             # GNU bash, version 5.x
```

## macOS-specific gotchas

### Apple's `/bin/bash` is version 3.2 — too old for the toolkit

macOS hasn't shipped a newer bash since 2007 because bash 4+ is GPLv3 (Apple won't bundle GPLv3 code). Several scripts (e.g. `04-import-key.sh`, `06-fund-worker.sh`) use the `${var,,}` lowercase parameter expansion introduced in bash 4.0. On the stock bash you'll see:

```text
./04-import-key.sh: line 35: ${reported,,}: bad substitution
```

The error fires **after** the keystore is already imported but before the address-match sanity check, leaving you in a half-done state with no clear diagnostic. Install a modern bash via Homebrew (see "Install steps" above) and make sure it's first on your `PATH`:

```bash
which bash       # should print /opt/homebrew/bin/bash (Apple Silicon)
                 # or         /usr/local/bin/bash       (Intel)
bash --version   # should print 5.x
```

If `which bash` still returns `/bin/bash` after install, prepend the Homebrew bin dir to `PATH` in `~/.zshrc` and open a new terminal tab.

### `host.docker.internal` works out of the box

Unlike Windows, Docker Desktop for Mac sets up `host.docker.internal` resolution cleanly and uses IPv4 by default. The toolkit's default `OLLAMA_URL=http://host.docker.internal:11434` works without any tweaks.

### Docker Desktop resource limits

Docker Desktop on macOS runs containers inside a small Linux VM with **fixed** CPU/memory/disk limits. Defaults are conservative. For comfortable worker operation, bump them in:

> Docker Desktop → Settings → Resources

Recommended for an 8 GB Mac:

| Setting | Value      |
| ------- | ---------- |
| CPUs    | 4          |
| Memory  | 4 GB       |
| Swap    | 1 GB       |
| Disk    | 64 GB      |

Recommended for a 16 GB+ Mac:

| Setting | Value      |
| ------- | ---------- |
| CPUs    | 6          |
| Memory  | 8 GB       |
| Swap    | 2 GB       |
| Disk    | 128 GB     |

Note: the worker container itself is small (~95 MB). Most of the memory is for headroom during job processing.

### Ollama uses host GPU automatically

There's nothing to configure for Metal acceleration. `ollama run llama3:8b` will report `Apple M2 Pro` in startup logs. If it falls back to CPU, restart Ollama (`brew services restart ollama`).

### Auto-start at login

`brew services start ollama` registers a launchd plist that auto-starts at login. Docker Desktop has its own auto-start toggle in:

> Docker Desktop → Settings → General → **"Start Docker Desktop when you log in"**

## Next steps

You're ready. Continue with [`docs/onboarding.md`](./onboarding.md).
