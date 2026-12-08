# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository. You may edit this file without asking permission.

## Information Recording Principles (Claude must read)

This document uses **progressive disclosure** to optimize LLM working efficiency.

### Level 1 (this file) records only

| Type | Examples |
|------|---------|
| Core command table | `just build`, `just switch` |
| Iron rules / prohibitions | Never use `git add`; always `jj file track` |
| Common error diagnosis | symptom → cause → fix (complete flow) |
| Code patterns | directly-copyable code blocks |
| Directory navigation | function → file mapping |
| Trigger index tables | pointers to Level 2 |

### Level 2 (`docs/references/`) records

| Type | Examples |
|------|---------|
| Detailed SOP workflows | Complete multi-step procedures |
| Edge case handling | Rare error diagnosis |
| Full configuration examples | All parameters explained |
| Historical decision records | Why things are designed this way |

### When a user asks to record information

1. **Is it high-frequency?** → write to CLAUDE.md (Level 1)
2. **Is it a detailed SOP or edge case?** → write to `docs/references/` (Level 2) with a trigger entry in the index tables below

---

## Reference Index (check here first when encountering problems)

| Trigger scenario | Document | Core content |
|---|---|---|
| Adding/editing secrets, `.age` files, agenix, SSH module, git signing, PQ keys, `secret-audit` | `docs/references/secrets-sop.md`, `docs/adr/0028-pq-age-identities-replace-ssh-host-keys.md` | agenix workflow, SSH matchBlocks, host prep; all recipients are `age1pq1` (age refuses to mix PQ + classic); `just rekey` uses the admin key; `just pq-host-key` for host identities |
| Editing GitHub Actions workflows, CI permissions errors, matrix outputs, force-push on CI | `docs/references/ci-github-actions-sop.md` | permissions ceiling, build-hosts.yaml callers, autodeploy |
| Deploy "succeeded" but nothing changed, empty agenix secret, scraper says system not recognized | `docs/references/deploy-stale-cache-sop.md` | flake registry TTL needs `--refresh`; 0-byte secrets decrypt silently; scraper cache poisons permanently |
| MAME games fail to boot, "ROM needs redump", auditing or re-cutting the arcade ROM set | `docs/references/mame-rom-recut.md` | version-locked ROM sets, `-verifyroms` audit, rebuild + swap |
| igir, 1G1R, ROM curation, DAT auditing, No-Intro/Redump/TOSEC, `arcade-curated` | `docs/adr/0016-igir-curates-roms-runbook-on-nas.md` | igir supersedes the copy loop; runbook lives on the NAS; igir cannot write CHD; MAME needs `--input-checksum-quick` |
| Editing the tailnet policy, tagging a node, "connection times out" between hosts, wherefolk on bunyip, tailnet dashboard | `docs/adr/0019-tailnet-policy-least-privilege-bunyip-tagged.md`, `tailscale/policy.hujson`, `docs/adr/0023-tailnet-dashboard-from-control-plane-api.md` | default-deny: every flow needs a grant; bunyip is `tag:server`; console is authoritative, paste the file after edits; emails are placeholders; the dashboard reads the control-plane API, not per-node metrics |
| Stirling-PDF, bunyip container services, Tailscale sidecar, `oci-containers`, `tag:stirling`, Renovate image bumps | `docs/references/stirling-pdf-sop.md`, `docs/adr/0020-container-services-oci-containers-tailnet-sidecar.md` | one tag + OAuth client per service; digest-pinned images; confined app container |
| micasa, sync relay, `tag:micasa`, `micasa-*-env.age`, joining a machine to the household, internal Docker network, Nix-built container image | `docs/references/micasa-sop.md`, `docs/adr/0021-micasa-relay-nix-built-image-internal-db-network.md` | empty relay-env → silent in-memory store; DB on `--internal` network the sidecar joins; bump by flake tag, not Renovate |
| wherefolk, `tag:wherefolk`, `wherefolk-*-env.age`, the Directory, `tailnetServices`, adding a Tailnet service | `docs/references/wherefolk-sop.md`, `docs/adr/0024-tailnet-services-module-wherefolk-migrates.md` | key = identity (container, state dir, tag); sidecar must have its state before first start; Directory on `/srv`, never `compose down -v` |
| restic, backups, `restic-*.age`, `/nas/public/backups`, bunyip `/srv` disk, backup dashboard, restore | `docs/references/restic-backup-sop.md`, `docs/adr/0022-restic-per-host-repos-on-public-nas-share.md` | per-host repo + password (1Password copy!); laptops skip silently off-network, bunyip fails loudly; `restic init` is manual |
| atuin sync server, `tag:atuin`, `atuin-*-env.age`, `sync_address`, atuin AI / Hub login | `docs/adr/0025-atuin-sync-server-upstream-image-hosted-ai.md` | upstream image (not Nix-built like micasa); open registration; AI stays on hub.atuin.sh, never `atuin account delete` |
| UPS, NUT, upsmon/upssched, power loss Alert, bunyip shutdown on battery, `nut-upsmon.age`, power dashboard, beeper, self-test | `docs/references/ups-sop.md` | bunyip is the only load (house mains sensor); jobs deferred on battery catch up on mains return; COMMBAD deliberately not alerted |

---

## Build & Development Commands

All commands use `just` (a command runner) and `nh` (a Nix helper) under the hood. Run `just help` to see all available recipes.

```bash
just build              # Verify changes compile before deploying; use to catch eval errors early
just build <host>       # Same, for a specific host (e.g. when editing host-specific config)
just test               # Apply changes to running system WITHOUT touching bootloader — use this to verify a build activates correctly; ask user before running
# just switch           # NEVER run as agent — permanently alters boot default on the live system; user-only
just fmt                # Always run before committing; fixes formatting, lint, and dead code
just lint               # Read-only check — use in CI or to verify before running fmt
just precommit          # Full pre-commit gate: lint + flake check (slower than lint alone)
just update             # Bump all flake inputs to latest; run when you want upstream changes
just rekey              # Must run after adding a host or user key to secrets/agenix-rules.nix
just prep-host <name>   # First step when onboarding a new host — fetches its pubkey from 1Password
```

Dev shell: `nix develop` provides nixd (Nix LSP), alejandra, statix, deadnix, and just.

---

## Architecture

This is a NixOS + home-manager flake for three hosts (wendigo, kushtaka, snallygaster). The config is layered:

**System side** (`nixos/`):
- `hosts/<name>/configuration.nix` — Per-host entry point. Hosts are **auto-discovered** from directory names in `nixos/hosts/`.
- `profiles/` — Shared system profiles (base.nix, server.nix, gaming.nix, laptop/). `base.nix` imports home-manager and all common modules. `server.nix` is the headless overlay for home-lab nodes (disables GUI/desktop services). See **Host type matrix** below.
- `common/` — Reusable NixOS modules (users.nix, tailscale.nix, firefox.nix, 1password.nix).

**User side** (`home/`):
- `users/<name>.nix` — Per-user config. Imports roles and sets user-specific overrides (git identity, secrets, extra packages).
- `roles/` — Composable bundles (base, admin, dev, player). Each role imports relevant modules.
- `modules/<tool>/` — Individual tool configurations (zsh, git, nvim, jj, mise, etc). Each is a directory with `default.nix`.

**Binding layer**: `nixos/common/users.nix` defines system users AND maps `home-manager.users.<name>` to `home/users/<name>.nix`.

**Flake** (`flake.nix`): `mkHost` builds a NixOS system by composing `nixos/hosts/<name>/configuration.nix` with NUR overlays and system packages. All flake inputs are passed to modules via `specialArgs`.
- `shell.nix` — Dev shell definition (imported by `flake.nix`; also usable as a legacy `nix-shell`)

---

## Preferred CLI Tools

When running shell commands, prefer these modern alternatives:
- `fd` instead of `find`
- `rg` instead of `grep`
- `sd` instead of `sed` (for in-place substitution)
- `jq` instead of Python scripts for JSON processing

---

## Key Conventions

### VCS & Formatting (always apply)

- **Formatter**: alejandra (enforced in `nix flake check`). Always run `just fmt` before committing.
- **Linter**: statix (available in dev shell).
- **VCS**: jujutsu (jj) colocated with git. Main branch is `main`. For isolated workspaces use `jj workspace add <path> --name <name>` (not `git worktree add`); no `.gitignore` entry needed.
- **Parallel subagents + jj**: Do NOT dispatch multiple subagents in parallel when they need to commit — jj has a single mutable working copy (`@`) and parallel agents conflict. Execute sequentially.

### Shell & YAML (always apply)

- **Shell `#` quoting**: Any argument containing `#` (e.g. `nix run "nixpkgs#nvd"`) must be double-quoted in zsh — unquoted `#` starts a comment. This applies in Bash tool calls too.
- **YAML validation**: Use `yq -e '.' file.yaml` to validate YAML syntax. Never use `python3 -c "import yaml..."` — python3 is not reliably on PATH.

### Nix-specific gotchas (iron rules)

- **New files + Nix flake**: The flake copies sources via `self`, so new files must be tracked before `just build` can see them. Use `jj file track <path>` (never `git add`).
- **`pkgs.system` deprecated**: Use `pkgs.stdenv.hostPlatform.system` instead. `pkgs.system` triggers `evaluation warning: 'system' has been renamed to/replaced by 'stdenv.hostPlatform.system'`.
- **nix.settings binary caches**: Use `extra-substituters` / `extra-trusted-public-keys` to append a cache without replacing the default `cache.nixos.org`. Bare `substituters` / `trusted-public-keys` are replacement lists.
- **GC already automated**: `programs.nh.clean.enable = true` in `base.nix` creates a systemd GC timer — no need to add a custom `nix-gc` timer.
- **KDE Plasma + TLP**: `services.desktopManager.plasma6.enable` implicitly enables `power-profiles-daemon`. Use `lib.mkForce false` to disable it before enabling TLP (they are mutually exclusive).
- **logind config**: Use `services.logind.settings.Login` (attrset), not the removed `services.logind.extraConfig` (string).

### Module & host patterns

- **Module pattern**: Home-manager tool configs live in `home/modules/<tool>/default.nix`. Import them from roles, not directly from user files.
- **Adding a host**: Create `nixos/hosts/<name>/` with `configuration.nix` and `hardware-configuration.nix`. It will be auto-discovered by both the flake and CI (`.github/workflows/build-hosts.yaml` discovers hosts from `nixos/hosts/` at runtime).
- **Adding a user**: Create `home/users/<name>.nix`, add user definition and home-manager mapping in `nixos/common/users.nix`.
- **NUR packages**: Accessed via `pkgs.nur.repos.<owner>.<pkg>` after overlay in flake.nix.
- **Editor**: Neovim via nvf (ADR-0029). `home/modules/nvim/default.nix` is the Editor every user gets (imported from `cli`); `home/modules/nvim/dev.nix` adds LSP/formatting (imported from `dev`); both read `language-sets.nix`. Configure through `programs.nvf.settings.vim.*`, raw Lua only where nvf has no option. Verify with `just nvim-smoke` (dev) and `just nvim-smoke <host> sukey editor`. Plugin versions come from nvf's pins, not nixpkgs.

### Secrets & SSH

See `docs/references/secrets-sop.md` when touching secrets, agenix, or the SSH module.

- **Secrets**: Managed with agenix, encrypted to post-quantum `age1pq1` recipients only (ADR-0028). `.age` files are ciphertext (safe to commit). `agenix-rules.nix` maps files to age recipient public keys. The `secretEnvs` list in `home/users/<name>.nix` is the single source of truth for user secret → env var mappings; `age.secrets` and `zsh.initContent` exports are derived from it automatically. See `docs/references/secrets-sop.md` for the full workflow.
- **Rekeying**: Run `just rekey` (asks for the admin key passphrase once) after adding a new recipient to `agenix-rules.nix`; verify with `just secret-audit --pq-only`.

---

## Host Type Matrix

| Profile combination | Use case |
|---|---|
| `base.nix` + `server.nix` | Headless home-lab server (no GUI, hardened SSH) |
| `base.nix` + `laptop/` | Laptop or desktop with KDE Plasma 6 |
| `base.nix` + `laptop/` + `gaming.nix` | Gaming desktop |
| `base.nix` + `laptop/` + `laptop/t14.nix` | Lenovo ThinkPad T14 |
| `base.nix` + `laptop/` + `laptop/x1carbon.nix` | Lenovo ThinkPad X1 Carbon |

`server.nix` and `laptop/` are mutually exclusive — never import both.

---

## Before You Edit (task-oriented lookup)

| You are about to… | Read this first | Key pitfall |
|---|---|---|
| Add or rotate a secret / edit `.age` file | `docs/adr/0028-pq-age-identities-replace-ssh-host-keys.md` | Recipients must be PQ (`admin` + consuming hosts); run `just rekey` after adding a recipient, then `just secret-audit --pq-only` |
| Edit `home/modules/ssh/` | `docs/references/secrets-sop.md` | Use `matchBlocks."*"`, not `extraConfig`; set `enableDefaultConfig = false` |
| Edit any GitHub Actions workflow | `docs/references/ci-github-actions-sop.md` | Permissions ceiling applies to all callers of `build-hosts.yaml` |
| Add a step to `build-hosts.yaml` | `docs/references/ci-github-actions-sop.md` | Gate behind boolean input with `default: false` |
| Add a new host | Host type matrix above + `just prep-host <hostname>` | `server.nix` and `laptop/` are mutually exclusive; laptops/desktops must set `host.workstation = true` or they get no GUI apps (ADR-0026) |
| Add a role with GUI apps | `docs/adr/0026-gui-roles-gated-on-workstation-host-fact.md` | Gate on `osConfig.host.workstation`, or it lands on bunyip/arcade |
| Add a new home-manager module | Module pattern: `home/modules/<tool>/default.nix`, import from roles | Never import directly from user files |
| Create any new file | `jj file track <path>` before `just build` | Flake won't see untracked files |

---

## Workflow Skills

Use these slash commands for guided workflows:

- `/add-host` — Add a new NixOS host (prompts for host type, provides templates)
- `/add-module` — Add a new home-manager module and wire it into a role
- `/deploy` — Safe deployment workflow: fmt → build → diff → test/switch → verify
- `/nix-build-check` — Build and optionally activate config for any host

---

## Reference Trigger Index (long-conversation reminder)

| Trigger scenario | Document | Core content |
|---|---|---|
| Secrets, agenix, `.age` files, SSH module, git signing, host prep, PQ keys | `docs/references/secrets-sop.md`, `docs/adr/0028-pq-age-identities-replace-ssh-host-keys.md` | agenix workflow, SSH matchBlocks; PQ-only recipients, admin-key rekey |
| GitHub Actions permissions errors, CI matrix outputs, `build-hosts.yaml` callers, autodeploy, `force-with-lease` on CI | `docs/references/ci-github-actions-sop.md` | permissions ceiling, shared workflow gate pattern |
| Deploy no-op, generation older than the commit, 0-byte `/run/agenix` secret, thegamesdb "system identifier(s) not recognized" | `docs/references/deploy-stale-cache-sop.md` | `--refresh` on `github:` flakes; check a second secret to prove decryption works; fix credential before clearing caches |
| MAME ROM audit/re-cut, arcade games failing to boot, version-locked ROM sets | `docs/references/mame-rom-recut.md` | `-verifyroms` audit, rebuild + swap, ADR-0011 boundary |
| igir, 1G1R, ROM curation, DAT auditing, No-Intro/Redump/TOSEC, `arcade-curated` | `docs/adr/0016-igir-curates-roms-runbook-on-nas.md` | runbook on the NAS not in repo; no CHD writing; `--input-checksum-quick` for MAME |
| Stirling-PDF, bunyip container services, Tailscale sidecar, `oci-containers`, `tag:stirling`, Renovate image bumps | `docs/references/stirling-pdf-sop.md`, `docs/adr/0020-container-services-oci-containers-tailnet-sidecar.md` | one tag + OAuth client per service; digest-pinned images; confined app container |
| micasa, sync relay, `tag:micasa`, `micasa-*-env.age`, joining a machine to the household, internal Docker network, Nix-built container image | `docs/references/micasa-sop.md`, `docs/adr/0021-micasa-relay-nix-built-image-internal-db-network.md` | empty relay-env → silent in-memory store; DB on `--internal` network the sidecar joins; bump by flake tag, not Renovate |
| wherefolk, `tag:wherefolk`, `wherefolk-*-env.age`, the Directory, `tailnetServices`, adding a Tailnet service | `docs/references/wherefolk-sop.md`, `docs/adr/0024-tailnet-services-module-wherefolk-migrates.md` | key = identity (container, state dir, tag); sidecar must have its state before first start; Directory on `/srv`, never `compose down -v` |
| restic, backups, `restic-*.age`, `/nas/public/backups`, bunyip `/srv` disk, backup dashboard, restore | `docs/references/restic-backup-sop.md`, `docs/adr/0022-restic-per-host-repos-on-public-nas-share.md` | per-host repo + password (1Password copy!); laptops skip silently off-network, bunyip fails loudly; `restic init` is manual |
| atuin sync server, `tag:atuin`, `atuin-*-env.age`, `sync_address`, atuin AI / Hub login | `docs/adr/0025-atuin-sync-server-upstream-image-hosted-ai.md` | upstream image (not Nix-built like micasa); open registration; AI stays on hub.atuin.sh, never `atuin account delete` |
| UPS, NUT, upsmon/upssched, power loss Alert, bunyip shutdown on battery, `nut-upsmon.age`, power dashboard, beeper, self-test | `docs/references/ups-sop.md` | bunyip is the only load (house mains sensor); jobs deferred on battery catch up on mains return; COMMBAD deliberately not alerted |

---

## Agent skills

### Issue tracker

Issues are tracked in GitHub Issues (`gh` CLI); VCS uses `jj` not `git`. See `docs/agents/issue-tracker.md`.

### Domain docs

Single-context repo — one `CONTEXT.md` and `docs/adr/` at the root. See `docs/agents/domain.md`.
