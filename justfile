# https://just.systems

set quiet

cachix_url := "https://asphaltbuffet.github.io/nix-config"
hostname := `hostname`
flake := justfile_directory()

[private]
default: help

# ─────────────────────────────────────────────────────────────────────────────
# Building & Deploying
# ─────────────────────────────────────────────────────────────────────────────

# Build configuration without activating
[group('build')]
build host=hostname:
    nh os build -H {{ host }} {{ flake }}

# Build the installer ISO
[group('build')]
iso:
    nix build {{ flake }}#installer
    echo "ISO: result/iso/nixos-installer.iso"

# Boot the installer ISO in QEMU (SSH: ssh -p 2222 nixos@localhost, exit: Ctrl+A X)
[group('build')]
vm disk="vm-disk.qcow2":
    #!/usr/bin/env bash
    set -euo pipefail
    iso=result/iso/nixos-installer.iso
    if [[ ! -f "$iso" ]]; then
        echo "No ISO found — run 'just iso' first"
        exit 1
    fi
    if [[ ! -f "{{ disk }}" ]]; then
        echo "Creating scratch disk: {{ disk }} (20G)"
        nix shell nixpkgs#qemu_test --command qemu-img create -f qcow2 "{{ disk }}" 20G
    fi
    echo "Booting $iso — SSH available at localhost:2222 (password: nixos)"
    echo "To remove the scratch disk afterwards: rm {{ disk }}"
    echo "Exit: Ctrl+A then X"
    nix shell nixpkgs#qemu_test --command qemu-system-x86_64 \
        -m 4096 \
        -smp 2 \
        -enable-kvm \
        -cdrom "$iso" \
        -drive file="{{ disk }}",format=qcow2 \
        -boot order=d \
        -nic user,model=virtio,hostfwd=tcp::2222-:22 \
        -nographic

# Build and activate configuration (makes it boot default)
[group('build')]
switch host=hostname:
    nh os switch -H {{ host }} {{ flake }}

# Build and activate without making it boot default
[group('build')]
test host=hostname:
    nh os test -H {{ host }} {{ flake }}

# ─────────────────────────────────────────────────────────────────────────────
# Maintenance
# ─────────────────────────────────────────────────────────────────────────────

# Update flake.lock and local packages to latest versions
[group('maintenance')]
update:
    nix flake update
    nix run {{ flake }}#update-claude-code -- {{ flake }}

# Remove old generations and garbage collect
[group('maintenance')]
clean generations="3" since="5d":
    nh clean all --keep {{ generations }} -K {{ since }} -a

# ─────────────────────────────────────────────────────────────────────────────
# Development
# ─────────────────────────────────────────────────────────────────────────────

# Apply formatting and linting fixes
[group('dev')]
fmt:
    alejandra -qq {{ flake }}
    statix fix {{ flake }}
    deadnix --edit {{ flake }}
    just --fmt --unstable

# Check formatting and linting
[group('dev')]
[no-exit-message]
lint:
    alejandra --check -qq {{ flake }}
    statix check {{ flake }}
    deadnix {{ flake }}
    just --check --fmt --unstable 1> /dev/null

# Check for evaluation warnings (deprecations, conflicts) for a host
[group('dev')]
[no-exit-message]
warnings host=hostname:
    #!/usr/bin/env bash
    set -euo pipefail
    # Evaluation warnings (lib.warn: renamed options, keybind conflicts, etc.)
    # are emitted on stderr during Nix eval — statix/deadnix don't catch them,
    # and `nh`/`nix build`'s progress UI scrolls past them. Plain `nix eval`
    # prints them cleanly. Evaluating toplevel covers the system config and
    # every home-manager user.
    attr="nixosConfigurations.{{ host }}.config.system.build.toplevel.outPath"
    warns=$(nix eval --raw "{{ flake }}#${attr}" 2>&1 >/dev/null | grep 'evaluation warning:' || true)
    if [[ -n "$warns" ]]; then
        echo "$warns"
        count=$(echo "$warns" | wc -l)
        echo ""
        echo "✗ {{ host }}: $count evaluation warning(s) found"
        exit 1
    fi
    echo "✓ {{ host }}: no evaluation warnings"

# Headless smoke test of the Editor as built for <user> on <host>
# profile: "dev" (user has the dev role) or "editor" (Editor only)
[group('dev')]
[no-exit-message]
nvim-smoke host=hostname user="grue" profile="dev":
    #!/usr/bin/env bash
    set -euo pipefail
    attr="nixosConfigurations.{{ host }}.config.home-manager.users.{{ user }}.programs.nvf.finalPackage"
    nvim="$(nix build --no-link --print-out-paths "{{ flake }}#${attr}")/bin/nvim"
    NVIM_SMOKE_PROFILE={{ profile }} "$nvim" --headless -i NONE -n \
        -c "luafile {{ flake }}/home/modules/nvim/smoke.lua"

# Show flake inputs and their versions
[group('dev')]
inputs:
    nix flake metadata {{ flake }}

# Format and check before committing
[group('dev')]
precommit: lint
    nix flake check {{ flake }}

# ─────────────────────────────────────────────────────────────────────────────
# SSH Key Management
# ─────────────────────────────────────────────────────────────────────────────

# Check 1Password SSH agent is running and has keys loaded
[group('ssh')]
ssh-agent-check:
    #!/usr/bin/env bash
    set -euo pipefail
    socket="$HOME/.1password/agent.sock"
    if [[ -S "$socket" ]]; then
        echo "✓ 1Password SSH agent socket exists"
        if SSH_AUTH_SOCK="$socket" ssh-add -l &>/dev/null; then
            echo "✓ Agent is responding with keys"
        else
            echo "✗ Agent socket exists but no keys returned"
            echo "  Is 1Password unlocked? Is SSH agent enabled in Settings → Developer?"
            exit 1
        fi
    else
        echo "✗ Agent socket not found at $socket"
        echo "  Start 1Password and enable SSH agent in Settings → Developer"
        exit 1
    fi

# Print step-by-step SSH key rotation instructions
[group('ssh')]
ssh-rotate:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "=== SSH Key Rotation Guide ==="
    echo ""
    echo "Step 1: Generate a new SSH key in 1Password:"
    echo "  New Item → SSH Key → name: grue-main-$(date +%Y%m) → Ed25519 → Generate"
    echo "  Copy the public key."
    echo ""
    echo "Step 2: Update home/modules/ssh/default.nix:"
    echo "  Replace signingKeyPub with the new public key string."
    echo ""
    echo "Step 3: Update nixos/common/users.nix:"
    echo "  Replace openssh.authorizedKeys.keys entry for grue."
    echo ""
    echo "Step 4: just switch (on all hosts)"
    echo "Step 5: Update GitHub SSH keys (auth + signing)."
    echo "Step 6: Update authorized_keys on any external servers."
    echo ""
    echo "Verify with: just ssh-verify"

# Verify SSH + signing setup end-to-end
[group('ssh')]
ssh-verify:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "=== SSH Setup Verification ==="
    echo ""

    socket="$HOME/.1password/agent.sock"

    # Agent check
    if [[ -S "$socket" ]] && SSH_AUTH_SOCK="$socket" ssh-add -l &>/dev/null; then
        echo "  1Password agent  ✓"
    else
        echo "  1Password agent  ✗  (not responding)"
    fi

    # GitHub auth
    # Note: `ssh -T git@github.com` always exits 1 (GitHub rejects shell access).
    # Capture output separately so pipefail doesn't treat the ssh exit code as failure.
    gh_output=$(SSH_AUTH_SOCK="$socket" ssh -T git@github.com 2>&1 || true)
    if echo "$gh_output" | grep -q "successfully authenticated"; then
        echo "  GitHub SSH auth  ✓"
    else
        echo "  GitHub SSH auth  ✗  (debug: SSH_AUTH_SOCK=$socket ssh -T git@github.com)"
    fi

    # Git signing config — use 'git config' (no --global) to read effective merged value.
    # This avoids a legacy ~/.gitconfig from shadowing home-manager's config.
    if git config gpg.format 2>/dev/null | grep -q "ssh"; then
        echo "  Git signing      ✓"
    else
        echo "  Git signing      ✗  (check home/modules/ssh/default.nix)"
    fi

    echo ""
    echo "Done."

# ─────────────────────────────────────────────────────────────────────────────
# Secrets
# ─────────────────────────────────────────────────────────────────────────────

# Re-encrypt all secrets after adding a new recipient to agenix-rules.nix.
# Decrypts with the admin PQ identity (a recipient of every file, ADR-0028),
# unwrapped once into /dev/shm so its passphrase is asked once, not per file.
[group('secrets')]
rekey:
    #!/usr/bin/env bash
    set -euo pipefail
    tmp=$(mktemp -d -p /dev/shm)
    trap 'rm -rf "$tmp"' EXIT
    nix shell --inputs-from {{ flake }} "nixpkgs#age" -c age -d -o "$tmp/admin" ~/.config/agenix/admin-pq.key.age
    cd {{ flake }}/secrets && AGENIX_RULES=./agenix-rules.nix agenix -r -i "$tmp/admin"

# Audit .age headers against agenix-rules.nix (never decrypts). --pq-only fails on classical stanzas.
[group('secrets')]
secret-audit *args:
    nix shell "nixpkgs#jq" -c bash {{ flake }}/scripts/secret-audit.sh {{ args }}

# List all available secrets
[group('secrets')]
secret-list:
    fd -e age . {{ flake }}/secrets/ -x basename -s .age | sort

# Edit a secret with the admin PQ identity (one passphrase prompt), e.g. `just secret-edit grue/github.age`
[group('secrets')]
secret-edit file:
    cd {{ flake }}/secrets && AGENIX_RULES=./agenix-rules.nix agenix -e "{{ file }}" -i ~/.config/agenix/admin-pq.key.age

# Check that each host's /var/lib/agenix/host-pq.key matches its committed age-pq.pub (default: all hosts)
[group('secrets')]
[no-exit-message]
pq-verify *hosts:
    #!/usr/bin/env bash
    set -euo pipefail
    cd {{ flake }}
    hosts="{{ hosts }}"
    [[ -n "$hosts" ]] || hosts=$(basename -a nixos/hosts/*/)
    keygen=$(nix build --no-link --print-out-paths --inputs-from . "nixpkgs#age")/bin/age-keygen
    fail=0
    for h in $hosts; do
        want="nixos/hosts/$h/age-pq.pub"
        [[ -s "$want" ]] || { echo "✗ $h: $want missing or empty"; fail=1; continue; }
        # Only the public half is derived on the host; the private key never leaves it.
        got=$(ssh -o BatchMode=yes -o ConnectTimeout=8 "$h" \
            "nix-store -r ${keygen%/bin/*} >/dev/null 2>&1; sudo -n $keygen -y /var/lib/agenix/host-pq.key" 2>/dev/null) || got=""
        if [[ -z "$got" ]]; then echo "✗ $h: unreachable or no readable key"; fail=1
        elif [[ "$got" == "$(cat "$want")" ]]; then echo "✓ $h"
        else echo "✗ $h: host key does not match $want (rekey needed)"; fail=1; fi
    done
    exit $fail

# Generate a host's PQ age identity, back it up to 1Password, install it on the host (ADR-0028)
[group('secrets')]
[no-exit-message]
pq-host-key hostname: _op-check
    #!/usr/bin/env bash
    set -euo pipefail
    pub="nixos/hosts/{{ hostname }}/age-pq.pub"
    doc="host-{{ hostname }}-age-pq"
    if [[ -f "$pub" ]]; then echo "✓ $pub exists; refusing to regenerate"; exit 0; fi
    # Never overwrite a live key: a host whose pub is missing locally may still be decrypting with it.
    state=$(ssh -o BatchMode=yes {{ hostname }} 'sudo -n sh -c "test -e /var/lib/agenix/host-pq.key && echo present || echo absent"' 2>/dev/null || true)
    case "$state" in
        absent) ;;
        present) echo "✗ {{ hostname }} already has a PQ key; fetch its pub with: just prep-host {{ hostname }}"; exit 1 ;;
        *) echo "✗ Cannot check {{ hostname }} (needs ssh + passwordless sudo)"; exit 1 ;;
    esac
    if op document get "$doc" --vault Service >/dev/null 2>&1; then
        echo "✗ 1Password already has $doc; install it instead of generating a new key"; exit 1
    fi
    tmp=$(mktemp -d -p /dev/shm)
    trap 'rm -rf "$tmp"' EXIT
    keygen() { nix shell --inputs-from . "nixpkgs#age" -c age-keygen "$@"; }
    keygen -pq -o "$tmp/key" 2>/dev/null
    keygen -y "$tmp/key" > "$tmp/pub"
    op document create "$tmp/key" --vault Service --title "$doc" --file-name host-pq.key >/dev/null
    # Over stdin: the key never lands in the host's /tmp.
    if ! ssh -o BatchMode=yes {{ hostname }} 'sudo -n install -D -m 0400 -o root -g root /dev/stdin /var/lib/agenix/host-pq.key' < "$tmp/key"; then
        op document delete "$doc" --vault Service >/dev/null 2>&1 || echo "  also delete the orphan 1Password document $doc"
        echo "✗ Install on {{ hostname }} failed; nothing changed"; exit 1
    fi
    mv "$tmp/pub" "$pub"
    echo "✓ {{ hostname }}: $(cut -c1-20 "$pub")… written to $pub, backed up, installed"

# Back up a host's existing PQ key (e.g. generated by nixos-bootstrap) to 1Password and write its pub
[group('secrets')]
[no-exit-message]
pq-host-backup hostname: _op-check
    #!/usr/bin/env bash
    set -euo pipefail
    doc="host-{{ hostname }}-age-pq"
    if op document get "$doc" --vault Service >/dev/null 2>&1; then echo "✓ $doc already in 1Password"; exit 0; fi
    tmp=$(mktemp -d -p /dev/shm)
    trap 'rm -rf "$tmp"' EXIT
    ssh -o BatchMode=yes {{ hostname }} 'sudo -n cat /var/lib/agenix/host-pq.key' > "$tmp/key"
    nix shell --inputs-from . "nixpkgs#age" -c age-keygen -y "$tmp/key" > "$tmp/pub"
    op document create "$tmp/key" --vault Service --title "$doc" --file-name host-pq.key >/dev/null
    mv "$tmp/pub" "nixos/hosts/{{ hostname }}/age-pq.pub"
    echo "✓ $doc backed up; nixos/hosts/{{ hostname }}/age-pq.pub written"

# Prep a new host: fetch pubkey from 1Password, add to host dir, then rekey
# Requires: op item in Service vault named host-<hostname> with field public_key
[group('secrets')]
[no-exit-message]
prep-host hostname: _op-check
    #!/usr/bin/env bash
    set -euo pipefail
    pubkey_file="nixos/hosts/{{ hostname }}/ssh_host_ed25519_key.pub"

    if [[ -f "$pubkey_file" ]]; then
        echo "✓ $pubkey_file already exists, skipping fetch"
    else
        echo "Fetching public key for {{ hostname }} from 1Password..."
        pubkey=$(op read "op://Service/host-{{ hostname }}/public_key") || {
            echo "✗ Failed to read op://Service/host-{{ hostname }}/public_key"
            echo "  Create a Service vault item named 'host-{{ hostname }}' with a 'public_key' field."
            exit 1
        }
        mkdir -p "nixos/hosts/{{ hostname }}"
        echo "$pubkey" > "$pubkey_file"
        echo "✓ Written to $pubkey_file"
    fi

    pq_file="nixos/hosts/{{ hostname }}/age-pq.pub"
    if [[ -f "$pq_file" ]]; then
        echo "✓ $pq_file already exists, skipping fetch"
    else
        tmp=$(mktemp -d -p /dev/shm)
        trap 'rm -rf "$tmp"' EXIT
        op document get "host-{{ hostname }}-age-pq" --vault Service --out-file "$tmp/key" || {
            echo "✗ No 1Password document host-{{ hostname }}-age-pq in Service vault"
            exit 1
        }
        nix shell --inputs-from . "nixpkgs#age" -c age-keygen -y "$tmp/key" > "$tmp/pub"
        mv "$tmp/pub" "$pq_file"
        echo "✓ Written to $pq_file"
    fi

    echo ""
    echo "Add {{ hostname }} = host \"{{ hostname }}\"; to the let block of secrets/agenix-rules.nix,"
    echo "list it as a recipient of the secrets it needs, then run: just rekey && just secret-audit --pq-only"
    echo "Commit the results and push before running nixos-install on the new host."

# ─────────────────────────────────────────────────────────────────────────────
# Info
# ─────────────────────────────────────────────────────────────────────────────

# List available hosts
[group('info')]
hosts:
    basename -a {{ flake }}/nixos/hosts/*/

# Show current system generation info
[group('info')]
generation:
    nixos-rebuild list-generations | head -5

# Show available commands
[group('info')]
help:
    just --list --unsorted

# ─────────────────────────────────────────────────────────────────────────────
# Auto-Deploy
# ─────────────────────────────────────────────────────────────────────────────

# Pause CI store-path publishing for a host (build still runs, Cachix still updated)
[group('autodeploy')]
autodeploy-skip host:
    #!/usr/bin/env bash
    if [ -f ".autodeploy-skip/{{ host }}" ]; then
        echo "{{ host }} is already skipped"
    else
        touch ".autodeploy-skip/{{ host }}"
        echo "Created .autodeploy-skip/{{ host }} — commit to activate"
    fi

# Resume CI store-path publishing for a host
[group('autodeploy')]
autodeploy-resume host:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ ! -f ".autodeploy-skip/{{ host }}" ]; then
        echo "{{ host }} is not currently skipped"
    else
        rm ".autodeploy-skip/{{ host }}"
        echo "Removed .autodeploy-skip/{{ host }} — commit to resume auto-deploy"
    fi

# Show the published store path for a host
[group('autodeploy')]
autodeploy-status host=hostname:
    curl -sfL "{{ cachix_url }}/hosts/{{ host }}/store-path" \
        && echo "" \
        || echo "No store path published yet for {{ host }}"

[no-exit-message]
[private]
_op-check:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! op whoami &>/dev/null; then
        echo "✗ 1Password is not signed in. Unlock 1Password and try again."
        exit 1
    fi
