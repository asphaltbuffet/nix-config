# nixos/common/wherefolk.nix
#
# wherefolk as a Tailnet service (CONTEXT.md; ADR-0020, ADR-0024): app container
# joined to its Tailnet sidecar (tailnet-services.nix). Migrated off upstream's
# deploy/compose.yaml. Tailnet side (tag:wherefolk, the 443-only grant for
# group:wherefolk-users) lives in tailscale/policy.hujson; runbook is
# docs/references/wherefolk-sop.md.
#
# Secrets, one per container: wherefolk-ts-env (TS_AUTHKEY), wherefolk-app-env
# (WHEREFOLK_FULL_PASSPHRASE; empty leaves the Full tier unavailable).
{config, ...}: let
  baseline = import ./container-baseline.nix;
in {
  imports = [./tailnet-services.nix];

  tailnetServices.wherefolk = {
    uid = 61003;
    authKeyFile = ../../secrets/wherefolk-ts-env.age;
    apps = ["wherefolk"];
    serve.https = 8080;
  };

  age.secrets.wherefolk-app-env = {
    file = ../../secrets/wherefolk-app-env.age;
    mode = "0400";
  };

  # The Directory lives on the data disk so the Data-disk backup covers it
  # (ADR-0024). Owned by the image's nonroot user; the app refuses to start
  # without directory.json, which the cutover copies in (wherefolk-sop.md).
  systemd.tmpfiles.rules = ["d /srv/wherefolk 0700 65532 65532 -"];

  # /srv is nofail: without this a slow or dead data disk leaves an empty
  # /srv/wherefolk on the root fs, and the app restart-loops on it until failed.
  systemd.services.docker-wherefolk.unitConfig.RequiresMountsFor = ["/srv/wherefolk"];

  virtualisation.oci-containers.containers.wherefolk = {
    image = "ghcr.io/asphaltbuffet/wherefolk:0.3.0@sha256:0665b2ca1e107bc1e739f76938f1e93248fbf3a9115831e0dc62f789d5182a92";
    environmentFiles = [config.age.secrets.wherefolk-app-env.path];
    # Fixed: the module's serve.json proxies to this port (tailnetServices.wherefolk.serve.https).
    environment.WHEREFOLK_PORT = "8080";
    volumes = ["/srv/wherefolk:/var/lib/wherefolk"];
    # Full baseline: the image already runs as nonroot (65532) and writes only
    # the Directory volume.
    extraOptions =
      baseline
      ++ [
        "--user=65532:65532"
        "--read-only"
        "--tmpfs=/tmp:rw,size=64m"
        "--memory=512m"
        "--cpus=1"
        "--pids-limit=256"
      ];
  };
}
