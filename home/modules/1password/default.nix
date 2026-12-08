{
  osConfig,
  lib,
  ...
}: {
  # The app is only installed where a desktop session runs (laptop profile);
  # headless hosts still get the desktop role, so skip the autostart there.
  # Launch the system copy: NixOS overrides it with polkitPolicyOwners, so
  # plain pkgs._1password-gui is a second ~590 MiB build, minus the override.
  xdg.configFile."autostart/1password.desktop" = lib.mkIf osConfig.services.desktopManager.plasma6.enable {
    text = ''
      [Desktop Entry]
      Type=Application
      Name=1Password
      Exec=/run/current-system/sw/bin/1password
      X-GNOME-Autostart-enabled=true
    '';
  };
}
