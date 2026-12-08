# home/modules/nvim/dev.nix
# The dev role's language layer on top of the Editor (ADR-0029): LSP, formatting
# and linting for the `dev` languages in language-sets.nix. nvf's per-language
# lsp.enable defaults to vim.lsp.enable, so every highlight-only language is
# opted out explicitly below; otherwise enabling LSP would start servers for
# YAML, C#, TypeScript, ….
{
  lib,
  pkgs,
  ...
}: let
  sets = import ./language-sets.nix;
  # nvf modules with no `lsp` option at all, so nothing to opt out of.
  noLspOption = ["make"];
  highlightOnly = lib.subtractLists (sets.dev ++ noLspOption) sets.editor;
in {
  # A dev-only language would get LSP options but stay disabled (enable comes
  # from the Editor list), silently doing nothing.
  assertions = [
    {
      assertion = lib.subtractLists sets.editor sets.dev == [];
      message = "home/modules/nvim/language-sets.nix: every `dev` language must also be in `editor`; missing: ${
        lib.concatStringsSep ", " (lib.subtractLists sets.editor sets.dev)
      }";
    }
  ];

  programs.nvf.settings.vim = {
    lsp = {
      enable = true;
      inlayHints.enable = true;

      servers = {
        gopls.settings.gopls = {
          analyses = {
            unusedparams = true;
            shadow = true;
          };
          staticcheck = true;
          gofumpt = true;
          hints = {
            assignVariableTypes = true;
            compositeLiteralFields = true;
            compositeLiteralTypes = true;
            constantValues = true;
            functionTypeParameters = true;
            parameterNames = true;
            rangeVariableTypes = true;
          };
        };

        # Rust tooling comes from the project's devshell (aoc pins fenix), not
        # the closure: nixpkgs rustfmt links librustc_driver, dragging in all of
        # rustc + LLVM (~1.8 GiB). Outside a devshell, Rust LSP is just absent.
        rust-analyzer.cmd = lib.mkForce ["rust-analyzer"];

        # No nvf language module for Fortran; the grammar is in languages.nix.
        fortls = {
          enable = true;
          cmd = ["${pkgs.fortls}/bin/fortls"];
          filetypes = ["fortran"];
          root_markers = [".fortls" ".git"];
        };
      };
    };

    languages = lib.mkMerge [
      (lib.genAttrs sets.dev (lang: {
        lsp.enable = true;
        # Python formatting is wired by hand below: nvf's python format types
        # have no organize-imports step.
        format.enable = lang != "python";
      }))
      (lib.genAttrs highlightOnly (_: {lsp.enable = false;}))
      {
        go = {
          format.type = ["goimports" "gofumpt"];
          extraDiagnostics.enable = true; # golangci-lint
        };
        nix = {
          lsp.servers = ["nixd"];
          extraDiagnostics.enable = true; # statix + deadnix, as in `just lint`
        };
        python.lsp.servers = ["pyright"];
        bash.extraDiagnostics.enable = true; # shellcheck
        typst.extensions.typst-preview-nvim.enable = true;
      }
    ];

    # Python: organize imports, then format (the old conform order), using nvf's
    # preset formatters. formatters_by_ft is a shallow `attrs` option, so this
    # only works because python's own nvf formatting is disabled above.
    formatter.conform-nvim = {
      presets = {
        ruff.enable = true;
        ruff-organize-imports.enable = true;
      };
      setupOpts.formatters_by_ft.python = ["ruff-organize-imports" "ruff"];
      # From PATH, like rust-analyzer above.
      setupOpts.formatters.rustfmt.command = lib.mkForce "rustfmt";
    };

    visuals.fidget-nvim.enable = true;

    diagnostics = {
      enable = true;
      config = {
        virtual_text = {
          prefix = "●";
          source = true;
        };
        signs = true;
        underline = true;
        update_in_insert = false;
        severity_sort = true;
        float = {
          border = "rounded";
          source = true;
        };
      };
    };

    keymaps = [
      {
        mode = "n";
        key = "<leader>li";
        lua = true;
        action = "function() vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled()) end";
        desc = "Toggle inlay hints";
      }
      # Global fallback for nvf's buffer-local ,lf (set only on LspAttach), so
      # formatting still works when a server fails to start.
      {
        mode = "n";
        key = "<leader>lf";
        lua = true;
        action = "function() require('conform').format({ lsp_format = 'fallback' }) end";
        desc = "Format buffer";
      }
      {
        mode = "n";
        key = "<F4>";
        action = ":Telescope lsp_document_symbols<CR>";
        desc = "Document symbols";
        silent = true;
      }
    ];

    binds.whichKey.register."<leader>l" = "+LSP";
  };
}
