# Security

How the toolkit handles keys, what your attack surface looks like, and the hardening you can layer on top.

## Threat model

There are three classes of secret involved in running a worker. Their loss has very different consequences:

| Secret              | What an attacker can do with it                                                                                                                                                               | Where the toolkit stores it                                                           | Practical risk tier |
| ------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------- | ------------------- |
| `FUNDER_PRIVKEY`    | Drain your funder wallet — could be tens of thousands of LCAI or more.                                                                                                                        | **Not persisted by the toolkit.** Session env var only.                               | **Critical**        |
| `WORKER_PRIVKEY`    | Drain the worker wallet (rewards + ~5 LCAI gas buffer). Call `deregister` to release stake, then drain it too. Triggers a full lifecycle that takes minutes; you'd notice if you're watching. | `scripts/<shell>/secrets.{ps1,env}`, ACL'd to current user.                           | **High**            |
| `WORKER_PASSWORD`   | Combined with the keystore file (`~/lightchain-worker/keys/eth-keystore/...`), an attacker can decrypt the worker privkey. Same impact as having `WORKER_PRIVKEY` directly.                   | Same file as `WORKER_PRIVKEY`. (Effectively redundant in our setup — see note below.) | **High**            |

> **Note on `WORKER_PASSWORD` redundancy**: in the toolkit's default layout, `WORKER_PRIVKEY` and `WORKER_PASSWORD` live in the same file (`secrets.ps1` / `secrets.env`). Anyone who reads the file gets both. The password is only a defense-in-depth layer for the keystore file itself, useful if (and only if) the keystore leaks but `secrets.{ps1,env}` doesn't.
>
> **Why the worker key sits "in the open" at all**: the worker container has to sign on-chain txs (ack, complete) on every job, dozens of times per day. A hardware-wallet-mediated signing flow isn't feasible at that latency. So the privkey has to be reachable by an automated process. The Lightchain design accepts this and asks you to treat the worker key as **hot working capital** — fund it minimally, sweep rewards regularly to a cold wallet.

## What the toolkit does by default

1. **Generates a brand-new key for the worker** (Phase 00). Never reuses your funder. Sanity-checks that the printed address derives from the printed privkey.
2. **Generates a strong random `WORKER_PASSWORD`** (24-byte / 32-char base64-ish) on first run. You don't have to think of one.
3. **Restricts ACLs on `secrets.{ps1,env}`** to your user account only:
   - PowerShell: removes inheritance and grants Full Control to `$env:USERDOMAIN\$env:USERNAME`.
   - Bash: `chmod 600`.
4. **Redacts the keystore password** in the debug "+ docker run" lines printed by `Invoke-Worker` so it doesn't show up in terminal scrollback or shared screenshots.
5. **Refuses to send LCAI to itself** in Phase 06 — if `FUNDER_PRIVKEY` derives to the same address as `WORKER_ADDR`, the script aborts before sending the tx.
6. **Aborts re-imports** in Phase 04 if a keystore file already exists, so you can't accidentally overwrite a registered keystore with a different privkey.
7. **Prefers session-only `FUNDER_PRIVKEY`** — Phase 06 reads from `$env:FUNDER_PRIVKEY` if set, otherwise prompts you via `Read-Host -AsSecureString` / `read -rs` (hidden input). The funder key never has to touch `secrets.{ps1,env}`.
8. **`.gitignore`s the secrets and resolved files** so they can't be accidentally committed.

## Recommended additional hardening

### 1. Use a hardware wallet for the funder

Phase 06 accepts a raw hex privkey because it uses `cast send`. To use a Ledger / Trezor instead, swap the funder portion of Phase 06 for a wallet-UI send (MetaMask, Frame, Rabby) to `$env:WORKER_ADDR` — same outcome, no privkey ever in software.

The toolkit's other phases never need the funder key, so this fully eliminates the highest-risk secret from your machine.

### 2. Sweep rewards on a schedule

The longer rewards sit in the worker wallet, the more painful a worker-key compromise would be. Sweep on a schedule that matches your risk tolerance.

```bash
# Linux cron: sweep every Sunday at 03:00 to cold storage
0 3 * * 0 cd /home/you/lightchain-worker-toolkit && FORCE=1 ./scripts/bash/sweep-rewards.sh 0xYourCold 1 >> /var/log/lcai-sweep.log 2>&1
```

```powershell
# Windows Task Scheduler equivalent
schtasks /Create /SC WEEKLY /D SUN /TN "LCAI Sweep" /TR "powershell.exe -File C:\path\to\sweep-rewards.ps1 -To 0xYourCold -GasBuffer 1" /ST 03:00
```

### 3. Lock down the keystore directory

The keystore file at `~/lightchain-worker/keys/eth-keystore/UTC--...` is encrypted with `WORKER_PASSWORD`, but the encryption parameters (`scrypt` N=262144 by default) only delay a focused attacker by a few CPU-hours. ACL it:

```powershell
# Windows
$acl = Get-Acl "$env:USERPROFILE\lightchain-worker\keys"
$acl.SetAccessRuleProtection($true, $false)
$acl.ResetAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
    "$env:USERDOMAIN\$env:USERNAME", "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"
)))
Set-Acl "$env:USERPROFILE\lightchain-worker\keys" $acl
```

```bash
# Linux/macOS
chmod 700 ~/lightchain-worker
chmod 700 ~/lightchain-worker/keys
chmod 700 ~/lightchain-worker/keys/eth-keystore
chmod 600 ~/lightchain-worker/keys/eth-keystore/*
chmod 600 ~/lightchain-worker/keys/worker-encryption.key
```

### 4. Don't expose the metrics port to the network

The toolkit binds `127.0.0.1:9101` **inside the container** for metrics, not on the host. If you change that to host-bind (e.g. for Prometheus scraping):

- Bind to `127.0.0.1:9101:9101`, never `0.0.0.0:9101:9101`. Metrics include addresses and per-job timing — useful intelligence for an attacker.
- If you must remote-scrape, put it behind a TLS-terminating reverse proxy with auth.

### 5. Separate the worker machine from your personal workstation

If you run the worker on the same machine you browse the web from, a compromised browser process can read your filesystem and exfiltrate `secrets.ps1`. For real money, run the worker on a dedicated mini-PC, NUC, or VPS that does nothing else.

### 6. Network isolation (Linux)

If your worker machine runs only the worker + Ollama, you can lock down outbound traffic to just the endpoints it needs:

```bash
sudo ufw default deny outgoing
sudo ufw default deny incoming
sudo ufw allow out to any port 443 proto tcp comment "TLS for RPC + gateway + beacon"
sudo ufw allow out to any port 53 proto udp comment "DNS"
# Allow Ollama loopback for the worker container - covered by the docker bridge,
# no firewall rule needed
sudo ufw enable
```

This is overkill for most users but worth it if the machine is exposed to the public internet.

### 7. Encrypt the disk

If the machine is portable (laptop) or shared, full-disk encryption is non-negotiable:

- **Windows**: BitLocker (Pro / Enterprise) — Settings → System → Storage → Advanced storage settings → Disks & volumes → enable BitLocker per volume.
- **macOS**: FileVault — System Settings → Privacy & Security → FileVault.
- **Linux**: LUKS at install time (most distro installers offer this).

Without FDE, anyone with physical access can mount the disk in another machine and read `secrets.ps1` directly.

## Incident response

If you suspect the worker key has been compromised:

1. **Immediately deregister** — the on-chain `deregister` tx releases your stake back to the worker wallet.

   ```powershell
   .\scripts\powershell\deregister.ps1 -Force
   ```

2. **Sweep the worker wallet to a fresh cold wallet** (NOT your normal funder if you suspect the funder is also compromised).

   ```powershell
   .\scripts\powershell\sweep-rewards.ps1 -To 0xFreshColdWallet -GasBuffer 0
   ```

3. **Stop the container.**

   ```powershell
   .\scripts\powershell\stop.ps1
   ```

4. Generate a new worker key, re-fund, re-register — but **on a different machine** if you believe the compromise was via the host. The reused machine is contaminated until you've rotated all secrets and reinstalled the OS.

The deregister → sweep flow has a small race window: between the deregister tx confirming and your sweep tx confirming, the attacker can also try to sweep. In practice they'd need to be watching the chain in real-time AND have automation to react. If you're worried, send both txs from the same shell with the second one immediately ready to fire.

## Reporting security issues

See [`SECURITY.md`](../SECURITY.md) at the repo root for the disclosure policy.
