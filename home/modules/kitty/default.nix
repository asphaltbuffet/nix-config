# home/modules/kitty/default.nix
{pkgs, ...}: {
  programs.kitty = {
    enable = true;

    shellIntegration.enableZshIntegration = true;
    themeFile = "gruvbox-dark";
    font = {
      package = pkgs.fira-code;
      name = "Fira Code";
      size = 14;
    };

    keybindings = {
      "ctrl+shift+t" = "new_tab_with_cwd";
      "ctrl+shift+enter" = "new_window_with_cwd";
    };

    settings = {
      window_padding_width = "0 0 0 8"; # top right bottom left

      # fonts
      disable_ligatures = "cursor";
      # Nerd Font icons (starship, nvim) live in the Private Use Area. kitty's
      # builtin Symbols Nerd Font Mono is only a last resort, so Unifont CSUR
      # (ConScript scripts in the PUA) wins and renders wrong glyphs. Naming
      # the font here makes kitty use its builtin copy; nothing to install.
      # nom's ∑ (U+2211, missing from Fira Code) is mapped in extraConfig.
      symbol_map = "U+E000-U+F8FF,U+F0000-U+FFFFD Symbols Nerd Font Mono";
      scrollbar = "scrolled-and-hovered";
      cursor_blink_interval = -1;
      enable_audio_bell = false;
      tab_bar_style = "powerline";
      wayland_enable_ime = false;
      shell = ".";
      editor = ".";

      # legibility: TUIs (e.g. micasa) stack ANSI faint on already-dim greys,
      # which kitty's default dim_opacity (0.4) renders near-invisible.
      dim_opacity = "0.75";
      text_fg_override_threshold = "4.5 ratio"; # WCAG AA minimum contrast
    };
    # settings is an attrset, so a second symbol_map line must go here.
    extraConfig = ''
      symbol_map U+2211 DejaVu Sans Mono
    '';
  };
}
