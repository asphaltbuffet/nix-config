# nixos/common/local-cache.nix
#
# Local cache (CONTEXT.md): bunyip's pull-through proxy of the upstream
# binary caches, reached at bunyip.local over mDNS so it exists only on the
# home LAN.
#
# Client half (every host, imported by base.nix): ask the Local cache first,
# fall back to upstream. Away from home bunyip.local does not resolve and Nix
# moves on. No new trusted key: ncps passes upstream signatures through
# unchanged (signNarinfo = false), so bunyip is an untrusted relay and cannot
# serve anything upstream did not sign.
#
# Server half (services.localCache.server.enable, bunyip only): see below.
{lib, ...}: let
  port = 8501;

  # Single source of truth for upstream caches: clients trust these keys and
  # ncps proxies these URLs. Never add a bunyip/ncps key here.
  upstreams = {
    "https://cache.nixos.org" = "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=";
    "https://nix-config-grue.cachix.org" = "nix-config-grue.cachix.org-1:9VBdph98gMqkzdSO5mCh3ReESB3IbvyQ08jzT1fB1Q8=";
    "https://asphaltbuffet.cachix.org" = "asphaltbuffet.cachix.org-1:X7blz7HiaFpaq9Om6pYaKHWAaq7jAbjdQdareQQpJmU=";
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
          ["http://bunyip.local:${toString port}?priority=10"]
          ++ lib.attrNames extraUpstreams;
        extra-trusted-public-keys = lib.attrValues extraUpstreams;
        # Bound the wait when bunyip is unreachable (away, or ncps down).
        connect-timeout = 5;
      };

      # bunyip.local is resolved over mDNS; the laptop and server profiles
      # already enable this, arcade does not.
      services.avahi = {
        enable = true;
        nssmdns4 = true;
      };
    }
  ];
}
