# nixos/common/local-cache.nix
#
# Local cache (CONTEXT.md): bunyip's pull-through proxy of the upstream
# binary caches, reached over the tailnet by its MagicDNS name. Not mDNS: Nix
# forces its own host lookups to "files dns", so it never resolves *.local.
#
# Client half (every host, imported by base.nix): ask the Local cache first,
# fall back to upstream. With Tailscale down the name does not resolve and Nix
# moves on. Needs tcp:8501 in the operator-to-tag:server grant
# (tailscale/policy.hujson). No new trusted key: ncps passes upstream signatures through
# unchanged (signNarinfo = false), so bunyip is an untrusted relay and cannot
# serve anything upstream did not sign.
#
# Server half (services.localCache.server.enable, bunyip only): see below.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.localCache;
  port = 8501;
  storage = "/srv/ncps";

  # Single source of truth for upstream caches: clients trust these keys and
  # ncps proxies these URLs. Never add a bunyip/ncps key here.
  upstreams = {
    "https://cache.nixos.org" = "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=";
    "https://nix-config-grue.cachix.org" = "nix-config-grue.cachix.org-1:9VBdph98gMqkzdSO5mCh3ReESB3IbvyQ08jzT1fB1Q8=";
    "https://asphaltbuffet.cachix.org" = "asphaltbuffet.cachix.org-1:X7blz7HiaFpaq9Om6pYaKHWAaq7jAbjdQdareQQpJmU=";
    # Some flake-input sources in nix-config-grue carry only nix-community's
    # signature (substituted from there before being pushed), so trust it too.
    "https://nix-community.cachix.org" = "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=";
  };
  # cache.nixos.org is already in Nix's default substituters and trusted keys.
  extraUpstreams = removeAttrs upstreams ["https://cache.nixos.org"];
in {
  options.services.localCache.server.enable =
    lib.mkEnableOption "the Local cache (ncps pull-through proxy) on this host";

  config = lib.mkMerge [
    {
      nix.settings = {
        # priority=10 beats cache.nixos.org (40) and Cachix (41), so the Local
        # cache is asked first. ncps advertises 10 itself; explicit so the
        # order never depends on it.
        extra-substituters =
          ["http://bunyip.armadillo-toad.ts.net:${toString port}?priority=10"]
          ++ lib.attrNames extraUpstreams;
        extra-trusted-public-keys = lib.attrValues extraUpstreams;
        # When bunyip is unreachable (off the tailnet, or powered off), Nix only disables
        # a failing cache for 60 s if fallback is on; without it every store
        # path retries bunyip ~5 times. Cost: if every cache fails for a path,
        # Nix builds it from source instead of erroring. connect-timeout stays
        # at Nix's default: it is global, and low values break slow DNS.
        fallback = true;
      };
    }

    (lib.mkIf cfg.server.enable {
      services = {
        ncps = {
          enable = true;
          # ncps 0.10.1 binds its ncps_* instruments to the discard OTel
          # provider it installs first, so /metrics lacks them (regression of
          # kalbasit/ncps#1337). Drop once a release exports them.
          package = pkgs.ncps.overrideAttrs (old: {
            patches = (old.patches or []) ++ [./ncps-prometheus-metrics.patch];
          });
          server.addr = ":${toString port}";
          prometheus.enable = true;
          analytics.reporting.enable = false; # defaults to true upstream
          cache = {
            # Required by the module (names the signing key it generates);
            # unused for signing because signNarinfo = false.
            hostName = "bunyip.local";
            # Pass upstream signatures through: clients verify against
            # upstream keys and never trust bunyip (CONTEXT.md: Local cache).
            signNarinfo = false;
            storage.local = storage; # SQLite DB defaults to ${storage}/db/
            # In-flight downloads (multi-GB NARs) land on the data disk, not
            # bunyip's root disk, and the final move stays on one filesystem.
            tempPath = "${storage}/tmp";
            maxSize = "200G";
            # maxSize is only enforced when LRU has a schedule (default null).
            lru.schedule = "0 4 * * *";
            upstream = {
              urls = lib.attrNames upstreams;
              publicKeys = lib.attrValues upstreams;
            };
          };
        };

        # Prometheus runs on this same host (monitoring.nix). Health is visible
        # on the Local cache dashboard; no ntfy alert, because when the cache
        # is down hosts just use upstream as before.
        prometheus.scrapeConfigs = lib.mkIf config.services.prometheus.enable [
          {
            job_name = "ncps";
            static_configs = [{targets = ["127.0.0.1:${toString port}"];}];
          }
        ];

        # Answer for bunyip.local on the LAN.
        avahi = {
          openFirewall = true;
          settings.publish = {
            disable-publishing = false;
            publish-addresses = true;
          };
        };
      };

      systemd = {
        tmpfiles.rules = ["d ${storage} 0700 ncps ncps -"];
        # /srv is nofail: without this a dead data disk leaves ncps filling an
        # empty ${storage} on the root fs. Down instead; clients fall back.
        services.ncps.unitConfig.RequiresMountsFor = [storage];
      };

      # LAN clients. tailscale0 is already trusted; the router NATs the rest.
      networking.firewall.allowedTCPPorts = [port];
    })
  ];
}
