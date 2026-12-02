let
  # ── PQ (ML-KEM-768 + X25519) recipients, ADR-0028 ─────────────────────
  # age refuses to mix PQ and classic recipients, so every key here is PQ.
  # `admin` is the passphrase-wrapped rekey identity (1Password: agenix-admin-pq);
  # host keys live at /var/lib/agenix/host-pq.key on each host.
  pq = path: builtins.replaceStrings ["\n"] [""] (builtins.readFile path);
  host = name: pq ../nixos/hosts/${name}/age-pq.pub;
  admin = pq ./admin-pq.pub;
  grue = pq ./grue-pq.pub;
  wendigo = host "wendigo";
  kushtaka = host "kushtaka";
  snallygaster = host "snallygaster";
  bunyip = host "bunyip";
  arcade = host "arcade";
in {
  # ── System secrets ──────────────────────────────────────────────────────
  # thegamesdb.net scraper API key. Only the cabinet needs it; the admin key
  # can edit it without the cabinet's host key.
  "arcade/thegamesdbKey.age".publicKeys = [admin arcade];
  # Only bunyip runs Grafana; the admin key can edit it.
  "grafanaKey.age".publicKeys = [admin bunyip];
  # Shared token between Grafana and grafana-image-renderer, as an env file
  # (AUTH_TOKEN= for the renderer, GF_RENDERING_RENDERER_TOKEN= for Grafana).
  # Only bunyip runs them; the admin key can edit it.
  "grafanaRendererToken.age".publicKeys = [admin bunyip];

  # Tailscale API exporter env (TAILSCALE_TAILNET, TAILSCALE_OAUTH_CLIENT_ID,
  # TAILSCALE_OAUTH_CLIENT_SECRET): a read-only OAuth client, ADR-0023. Only bunyip runs it.
  "tailscale-exporter-env.age".publicKeys = [admin bunyip];

  # wherefolk (ADR-0024): one env file per container, so the sidecar never sees
  # the Full-tier passphrase. Only bunyip runs them.
  "wherefolk-ts-env.age".publicKeys = [admin bunyip];
  "wherefolk-app-env.age".publicKeys = [admin bunyip];

  # Stirling-PDF Tailscale sidecar env (TS_AUTHKEY, OAuth client for tag:stirling). Only bunyip runs it.
  "stirling-env.age".publicKeys = [admin bunyip];

  # micasa relay (ADR-0021): one env file per container, only bunyip runs them.
  # The Postgres password appears in both db-env and relay-env (DATABASE_URL).
  "micasa-ts-env.age".publicKeys = [admin bunyip];
  "micasa-db-env.age".publicKeys = [admin bunyip];
  "micasa-relay-env.age".publicKeys = [admin bunyip];

  # atuin sync server (ADR-0025): one env file per container, only bunyip runs them.
  # The Postgres password appears in both db-env and server-env (ATUIN_DB_URI).
  "atuin-ts-env.age".publicKeys = [admin bunyip];
  "atuin-db-env.age".publicKeys = [admin bunyip];
  "atuin-server-env.age".publicKeys = [admin bunyip];

  # wherehouse Tailscale sidecar env (TS_AUTHKEY, OAuth client for tag:wherehouse). Only bunyip runs it.
  "wherehouse-ts-env.age".publicKeys = [admin bunyip];

  # restic repository passwords (ADR-0022): one per repo, readable only by the
  # owning host and the admin. A recovery copy lives in 1Password.
  "restic-wendigo.age".publicKeys = [admin wendigo];
  "restic-kushtaka.age".publicKeys = [admin kushtaka];
  "restic-snallygaster.age".publicKeys = [admin snallygaster];
  "restic-bunyip.age".publicKeys = [admin bunyip];
  "restic-bunyip-srv.age".publicKeys = [admin bunyip];

  # NUT upsd password for upsmon / self-test / beeper (bunyip-only, nothing
  # else is a NUT client). Regenerable: no 1Password copy.
  "nut-upsmon.age".publicKeys = [admin bunyip];

  # ── User secrets: grue ──────────────────────────────────────────────────
  # Decrypted by home-manager as grue with ~/.config/agenix/grue-pq.key (the same
  # key on every workstation, 1Password: grue-age-pq). Hosts are not recipients:
  # grue cannot read root-only host keys.
  "grue/goreleaser.age".publicKeys = [admin grue];
  "grue/context7.age".publicKeys = [admin grue];
  "grue/github.age".publicKeys = [admin grue];
  "grue/githubMcp.age".publicKeys = [admin grue];
  "grue/protonmailUsername.age".publicKeys = [admin grue];
  "grue/protonmailPassword.age".publicKeys = [admin grue];
  "grue/resend.age".publicKeys = [admin grue];
}
