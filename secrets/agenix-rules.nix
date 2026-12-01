let
  # ── PQ (ML-KEM-768 + X25519) recipients, ADR-0028 ─────────────────────
  pq = path: builtins.replaceStrings ["\n"] [""] (builtins.readFile path);
  adminPq = pq ./admin-pq.pub;
  bunyipPq = pq ../nixos/hosts/bunyip/age-pq.pub;

  # ── Host SSH public keys (system secrets) ─────────────────────────────
  wendigo = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDyrkGOX0lDcdIO5ehmjTzRhW9UEJwXRnFYAYbsFHz76";
  kushtaka = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKfVXEd5gyLbgYnmmi9yrGL8zQcU2v8iXioIlSsCzZ57";
  snallygaster = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFe7wihS5yWkQCZhkJI2YNFj+p6M1wLos+s+GBaCNTJG";
  bunyip = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILgMwoEXAp/dvXtN+jehEy7ZdbwP1idOPLjvlFbNhb1J";
  arcade = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJNATQe0rKnGoCJAH2dRqX3c/YnbQqqTinuhYX5tf5cD";

  # ── User SSH public keys (user secrets) ────────────────────────────────
  grue = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBCNN0FY6PqVhfejv10JDfq56G1DTR4RWNjPpt/LSNRN ben";
in {
  # ── System secrets ──────────────────────────────────────────────────────
  # thegamesdb.net scraper API key. Only the cabinet needs it; encrypted to
  # `grue` too so it can be edited without the cabinet's host key.
  "arcade/thegamesdbKey.age".publicKeys = [grue arcade];
  # Only bunyip runs Grafana; `grue` can edit it.
  "grafanaKey.age".publicKeys = [grue bunyip];
  # Shared token between Grafana and grafana-image-renderer, as an env file
  # (AUTH_TOKEN= for the renderer, GF_RENDERING_RENDERER_TOKEN= for Grafana).
  # Only bunyip runs them; `grue` can edit it.
  "grafanaRendererToken.age".publicKeys = [grue bunyip];

  # Tailscale API exporter env (TAILSCALE_TAILNET, TAILSCALE_OAUTH_CLIENT_ID,
  # TAILSCALE_OAUTH_CLIENT_SECRET): a read-only OAuth client, ADR-0023. Only bunyip runs it.
  "tailscale-exporter-env.age".publicKeys = [grue bunyip];

  # wherefolk (ADR-0024): one env file per container, so the sidecar never sees
  # the Full-tier passphrase. Only bunyip runs them.
  "wherefolk-ts-env.age".publicKeys = [grue bunyip];
  "wherefolk-app-env.age".publicKeys = [grue bunyip];

  # Stirling-PDF Tailscale sidecar env (TS_AUTHKEY, OAuth client for tag:stirling). Only bunyip runs it.
  "stirling-env.age".publicKeys = [grue bunyip];

  # micasa relay (ADR-0021): one env file per container, only bunyip runs them.
  # The Postgres password appears in both db-env and relay-env (DATABASE_URL).
  "micasa-ts-env.age".publicKeys = [grue bunyip];
  "micasa-db-env.age".publicKeys = [grue bunyip];
  "micasa-relay-env.age".publicKeys = [grue bunyip];

  # atuin sync server (ADR-0025): one env file per container, only bunyip runs them.
  # The Postgres password appears in both db-env and server-env (ATUIN_DB_URI).
  "atuin-ts-env.age".publicKeys = [grue bunyip];
  "atuin-db-env.age".publicKeys = [grue bunyip];
  "atuin-server-env.age".publicKeys = [grue bunyip];

  # wherehouse Tailscale sidecar env (TS_AUTHKEY, OAuth client for tag:wherehouse). Only bunyip runs it.
  "wherehouse-ts-env.age".publicKeys = [grue bunyip];

  # restic repository passwords (ADR-0022): one per repo, readable only by the
  # owning host and the admin. A recovery copy lives in 1Password.
  "restic-wendigo.age".publicKeys = [grue wendigo];
  "restic-kushtaka.age".publicKeys = [grue kushtaka];
  "restic-snallygaster.age".publicKeys = [grue snallygaster];
  "restic-bunyip.age".publicKeys = [grue bunyip];
  "restic-bunyip-srv.age".publicKeys = [grue bunyip];

  # NUT upsd password for upsmon / self-test / beeper (bunyip-only, nothing
  # else is a NUT client). Regenerable: no 1Password copy.
  # PQ pilot (ADR-0028).
  "nut-upsmon.age".publicKeys = [adminPq bunyipPq];

  # ── User secrets: grue ──────────────────────────────────────────────────
  # Decrypted by home-manager as grue, which cannot read root-only host keys
  # (bunyip logs "no readable identities"), so hosts are not recipients.
  "grue/goreleaser.age".publicKeys = [grue];
  "grue/context7.age".publicKeys = [grue];
  "grue/github.age".publicKeys = [grue];
  "grue/githubMcp.age".publicKeys = [grue];
  "grue/protonmailUsername.age".publicKeys = [grue];
  "grue/protonmailPassword.age".publicKeys = [grue];
  "grue/resend.age".publicKeys = [grue];
}
