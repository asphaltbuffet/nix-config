# home/modules/nvim/default.nix
# The Editor (CONTEXT.md, ADR-0029): one nvf-configured neovim for every user.
# Imported from the cli role. Language intelligence is layered on by ./dev.nix,
# which the dev role imports.
{inputs, ...}: {
  imports = [
    inputs.nvf.homeModules.default
    ./options.nix
    ./plugins.nix
    ./keymaps.nix
    ./languages.nix
  ];

  programs.nvf = {
    enable = true;
    defaultEditor = true; # sets EDITOR=nvim
    settings.vim = {
      viAlias = true;
      vimAlias = true;
    };
  };

  # nvf's defaultEditor only sets EDITOR; tools that prefer VISUAL should agree.
  home.sessionVariables.VISUAL = "nvim";
}
