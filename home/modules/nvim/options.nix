# home/modules/nvim/options.nix
# Editor-wide options, globals, filetype rules and small user commands.
{
  lib,
  osConfig,
  ...
}: let
  inherit (lib.generators) mkLuaInline;
  ft = pattern: desc: body: {
    event = ["FileType"];
    pattern = [pattern];
    group = "EditorFiletypes";
    inherit desc;
    callback = mkLuaInline "function() ${body} end";
  };
in {
  programs.nvf.settings.vim = {
    globals = {
      mapleader = ",";
      maplocalleader = ",";
      editorconfig = true;
    };

    lineNumberMode = "relNumber";
    searchCase = "smart";
    bell = "none";
    undoFile.enable = true;

    clipboard = {
      enable = true;
      registers = "unnamedplus";
      # Workstations run Plasma on Wayland. Headless hosts fall back to
      # Neovim's built-in OSC 52 provider over SSH.
      providers.wl-copy.enable = osConfig.host.workstation;
    };

    options = {
      tabstop = 4;
      softtabstop = 4;
      shiftwidth = 4;
      expandtab = true;
      hlsearch = true;
      incsearch = true;
      hidden = true;
      splitbelow = true;
      splitright = true;
      scrolloff = 3;
      mouse = "a";
      termguicolors = true;
      signcolumn = "yes";
      cursorline = true;
      laststatus = 2;
      title = true;
      wildmenu = true;
      fileformats = "unix,dos,mac";
      fileencoding = "utf-8";
      autoread = true;
      guicursor = "a:blinkon0";
    };

    augroups = [{name = "EditorFiletypes";}];
    autocmds = [
      (ft "go" "Go: hard tabs" "vim.opt_local.expandtab = false; vim.opt_local.tabstop = 4; vim.opt_local.shiftwidth = 4")
      (ft "python" "Python: PEP 8 layout" ''vim.opt_local.expandtab = true; vim.opt_local.shiftwidth = 4; vim.opt_local.tabstop = 8; vim.opt_local.softtabstop = 4; vim.opt_local.colorcolumn = "79"'')
      (ft "markdown" "Prose: spellcheck" "vim.opt_local.spell = true")
      (ft "gitcommit" "Prose: spellcheck" "vim.opt_local.spell = true")
      (ft "jjdescription" "Prose: spellcheck" "vim.opt_local.spell = true")
      (ft "make" "Make: hard tabs" "vim.opt_local.expandtab = false")
    ];

    luaConfigRC = {
      command-abbreviations = ''
        for _, pair in ipairs({
          { "W!", "w!" }, { "Q!", "q!" }, { "Qall!", "qall!" }, { "Wq", "wq" },
          { "Wa", "wa" }, { "wQ", "wq" }, { "WQ", "wq" }, { "W", "w" },
          { "Q", "q" }, { "Qall", "qall" },
        }) do
          vim.cmd.cnoreabbrev(pair[1], pair[2])
        end
      '';
      fix-whitespace = ''
        vim.api.nvim_create_user_command("FixWhitespace", [[%s/\s\+$//e]], {})
      '';
    };
  };
}
