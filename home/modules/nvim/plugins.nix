# home/modules/nvim/plugins.nix
# Theme, UI and editing plugins of the Editor, configured through nvf options.
# Plugins nvf has no module for are added through extraPlugins.
{
  lib,
  pkgs,
  ...
}: let
  inherit (lib.generators) mkLuaInline;
in {
  programs.nvf.settings.vim = {
    theme = {
      enable = true;
      name = "oxocarbon";
      style = "dark";
    };

    statusline.lualine = {
      enable = true;
      setupOpts = {
        options = {
          section_separators = "";
          component_separators = "|";
        };
        sections = {
          lualine_a = ["mode"];
          lualine_b = ["branch" "diff" "diagnostics"];
          lualine_c = [
            {
              "__unkeyed-1" = "filename";
              path = 1;
            }
          ];
          lualine_x = ["filetype"];
          lualine_y = ["progress"];
          lualine_z = ["location"];
        };
      };
    };

    visuals = {
      nvim-web-devicons.enable = true;
      indent-blankline = {
        enable = true;
        setupOpts = {
          indent.char = "┆";
          scope.enabled = true;
        };
      };
    };

    notes.todo-comments.enable = true;
    binds.whichKey.enable = true;
    comments.comment-nvim.enable = true;
    autopairs.nvim-autopairs.enable = true;

    utility = {
      motion.flash-nvim.enable = true;
      surround = {
        enable = true;
        # nvim-surround's own ys/ds/cs, not nvf's vendored set.
        useVendoredKeybindings = false;
      };
    };

    telescope = {
      enable = true;
      setupOpts.defaults = {
        layout_strategy = "horizontal";
        layout_config = {
          horizontal = {
            prompt_position = "bottom";
            preview_width = 0.6;
          };
          height = 0.4;
        };
        mappings.i = {
          "<C-t>" = mkLuaInline "require('telescope.actions').select_tab";
          "<C-x>" = mkLuaInline "require('telescope.actions').select_horizontal";
          "<C-v>" = mkLuaInline "require('telescope.actions').select_vertical";
        };
      };
      extensions = [
        {
          name = "fzf";
          packages = [pkgs.vimPlugins.telescope-fzf-native-nvim];
          setup.fzf.fuzzy = true;
        }
      ];
    };

    filetree.nvimTree = {
      enable = true;
      # nvf defaults this to true, which opens the tree on every startup;
      # keep it closed until <F3> toggles it.
      openOnSetup = false;
      setupOpts = {
        view.width = 50;
        filters = {
          dotfiles = false;
          git_ignored = true;
        };
        renderer.icons.show = {
          git = true;
          file = true;
          folder = true;
          folder_arrow = true;
        };
      };
    };

    git.gitsigns = {
      enable = true;
      setupOpts.signs = {
        add.text = "+";
        change.text = "~";
        delete.text = "_";
        topdelete.text = "‾";
        changedelete.text = "~";
      };
    };

    autocomplete.nvim-cmp.enable = true;
    snippets.luasnip.enable = true; # friendly-snippets is nvf's default provider

    extraPlugins = {
      vim-easy-align.package = pkgs.vimPlugins.vim-easy-align;
      vim-unimpaired.package = pkgs.vimPlugins.vim-unimpaired;
      vim-repeat.package = pkgs.vimPlugins.vim-repeat;
      nvim-lastplace = {
        package = pkgs.vimPlugins.nvim-lastplace;
        setup = "require('nvim-lastplace').setup({})";
      };
    };
  };
}
