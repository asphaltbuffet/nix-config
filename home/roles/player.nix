# home/roles/player.nix
# Gaming applications. Workstation-only (ADR-0026).
{
  pkgs,
  lib,
  osConfig,
  ...
}: {
  home.packages = lib.optionals osConfig.host.workstation (with pkgs; [
    mangohud # FPS/metrics overlay
    # Current Minecraft only: 1.20.5–1.21.x need Java 21, 26.x needs 25. The
    # default also bundles Java 8 and 17 (~0.65 GiB) for legacy modpacks.
    (prismlauncher.override {jdks = [jdk21 jdk25];})
  ]);
}
