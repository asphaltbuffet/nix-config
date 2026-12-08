# home/modules/nvim/languages.nix
# Editor half of language support: treesitter highlighting only. LSP, formatting
# and diagnostics stay off here (their nvf defaults follow global switches that
# only dev.nix turns on).
{
  lib,
  pkgs,
  ...
}: let
  sets = import ./language-sets.nix;
in {
  programs.nvf.settings.vim = {
    treesitter = {
      enable = true;
      highlight.enable = true;
      grammars = [pkgs.vimPlugins.nvim-treesitter.grammarPlugins.fortran];
    };

    languages = lib.mkMerge [
      {enableTreesitter = true;}
      (lib.genAttrs sets.editor (_: {enable = true;}))
      # typst-preview defaults on; it is a dev-layer tool (dev.nix enables it).
      {typst.extensions.typst-preview-nvim.enable = lib.mkDefault false;}
    ];
  };
}
