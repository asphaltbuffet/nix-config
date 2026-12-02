# Post-quantum age identities replace SSH keys as agenix identities

age v1.4.0 (2026-12-01) deprecated every classical recipient type: `ssh-ed25519`, `ssh-rsa` and native X25519 `age1…` keys. Its warning says files encrypted to them "could become retroactively decryptable in the future", and later age and rage releases will refuse to encrypt to them. Every secret here was encrypted to `ssh-ed25519` keys, and the repo is public, so all of that ciphertext is already harvestable. OpenSSH has no post-quantum key type that could become an age recipient. ADR-0006's shortcut, where the SSH host key doubled as the agenix identity, therefore cannot survive. Every secret is now encrypted to hybrid ML-KEM-768 + X25519 (`age1pq1…`) recipients only.

## Decisions

- **Keep agenix.** agenix shells out to Go `age`, and the locked nixpkgs ships age ≥ 1.3, which has PQ recipients built in. `age.identityPaths` accepts any file. Moving to PQ therefore needed only config and new keys, and no `age.secrets` consumer changed. The alternatives were behind agenix, not ahead of it:
  - ragenix's CLI and vaultix use Rust age crates without PQ.
  - agenix-rekey's default rage backend lacks PQ until rage 0.13.
  - sops-nix uses the same age feature, so moving to it would mean converting every file for no gain.
  - Fetching from 1Password at runtime was already rejected in ADR-0001.
- **Three kinds of PQ recipient, and no mixing.** age refuses to encrypt a file to both PQ and classic recipients, so every key in `secrets/agenix-rules.nix` is PQ:
  - **admin**: a passphrase-wrapped identity at `~/.config/agenix/admin-pq.key.age`, with its recovery copy in 1Password `Service/agenix-admin-pq`. It is a recipient of every file and is the only key `just rekey` uses.
  - **host**: one per host at `/var/lib/agenix/host-pq.key` (root, 0400), with its public half in `nixos/hosts/<host>/age-pq.pub` and a backup in `Service/host-<host>-age-pq`. Each secret goes only to the hosts that consume it.
  - **grue**: one user key shared by every workstation at `~/.config/agenix/grue-pq.key`, backed up in `Service/grue-age-pq`. It is the only non-admin recipient of `grue/*`. Hosts are not recipients of user secrets, because home-manager runs as the user and cannot read root-only host keys.
- **Host identities are generated before first boot.** This is ADR-0006's reasoning applied to the new key. `nixos-bootstrap` generates the PQ key next to the SSH host key. `just pq-host-key <host>` does it for existing hosts. It refuses if the host or 1Password already holds a key, and installs over stdin. `just pq-host-backup <host>` backs up a key that bootstrap generated. `just prep-host` derives the public key from the 1Password document.
- **`just secret-audit` is the check.** It compares every `.age` header with the rules (recipient count and types, no mixing), and `--pq-only` fails on any classical stanza. It reads headers only, never decrypts, and so can run anywhere. `mlkem768x25519` stanzas carry no recipient tag, so the audit cannot tell which PQ key a file targets. `just pq-verify` closes that gap by checking that every host's key still matches its committed `age-pq.pub`.

## Consequences

- Every host carries one more bootstrap secret. Losing `/var/lib/agenix/host-pq.key` means restoring it from 1Password, or generating a new key and rekeying. The SSH host key no longer matters to agenix.
- Re-encrypting does not protect history. The classical ciphertext committed from 2025-11-06 onwards stays in clones, forks and GitHub's caches. Every secret it contained is treated as future-compromised and is rotated at its provider. Deleted secrets still in history are revoked.
- PQ recipients are large: 1,959 characters for the public key and about 1.6 KB of header per recipient. This is why recipient lists are kept minimal.
- `agenix --check` only verifies SSH recipients, so it is no longer useful here. Use `just secret-audit --pq-only`.
- No hardware binding yet. age-plugin-tpm has no PQ support, and age-plugin-yubikey's PQ release is not in nixpkgs. Revisit both, and agenix-rekey's master-identity model, once rage 0.13 and age-plugin-yubikey 0.6 ship in nixpkgs.
- ADR-0006 still governs the SSH host key itself, which is now SSH-only.
