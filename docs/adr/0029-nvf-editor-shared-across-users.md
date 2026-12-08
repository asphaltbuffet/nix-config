# The Editor is an nvf config shared by every user

Neovim was configured through `programs.neovim`, with about 500 lines of Lua that Nix only concatenated, and it was installed only for users with the `dev` role. It is now configured through [nvf](https://github.com/NotAShelf/nvf), mostly with nvf's typed `vim.*` options. It is installed for every user as the **Editor** (CONTEXT.md), so that whoever helps another user edit a file finds the same keys and look. Language intelligence (LSP and formatting) is a separate layer that only the `dev` role adds.

## Decisions

- **Idiomatic nvf, escape hatches only where nvf has no option.** Plugins, languages and keymaps use nvf's own options. `extraPlugins` / `luaConfigRC` / `vim.lsp.servers` are used only for gaps, such as Fortran (no nvf language module) and plugins nvf does not package. Raw Lua is the exception, not a second config.
- **Theme is `oxocarbon`, replacing carbonfox.** nvf has no nightfox option. oxocarbon uses the same IBM Carbon palette and is natively supported.
- **home-manager module, not a standalone package.** `programs.nvf` in `home/modules/nvim/`. Nothing yet needs `nix run …#nvim` or the editor in the installer ISO. Moving to a shared module that is also exposed as a package costs little later, because the option tree is the same.
- **Two layers, one module directory.** `home/modules/nvim/default.nix` (the Editor, imported from `cli`) enables languages with highlighting only. `home/modules/nvim/dev.nix` (imported from `dev`) turns on `vim.lsp.enable` and enables LSP and formatting per language. Both layers read one shared language list (`language-sets.nix`). nvf's per-language `lsp.enable` defaults to the global `vim.lsp.enable`, so the dev layer must explicitly opt highlight-only languages *out* of LSP. Otherwise turning on LSP for Go would also start servers for YAML, C# and TypeScript.
- **The input tracks nvf main and follows `nixpkgs`**, like every other input, and is bumped by `just update`. nvf's main branch targets nixpkgs-unstable, which this flake runs. Release tags target stable.
- **Root's editor is the NixOS default (nano).** The Editor is home-manager-only. `sudoedit` runs the user's Editor for privileged edits, so only break-glass root shells see nano. The laptop profile's system vim and the legacy `home/modules/vim` are removed.
- **Core movement keys stay personal; plugin features use nvf's prefixed groups.** Windows, buffers, clipboard and visual moves keep their old keys. Telescope, LSP and diagnostics move under which-key prefixes. Flash (the jump plugin) keeps all of nvf's default keys, so besides `s` it takes normal `S` (treesitter select, replacing the built-in substitute-line), visual and operator-pending `R`, and operator-pending `r`. This also ends the old `<Leader>e`/`<Leader>q` collisions, where LSP buffers silently shadowed the global bindings.

## Considered Options

- **Keep `programs.neovim` + Lua.** Rejected: behavior was opaque to Nix evaluation, and the conflicts between buffer-local and global keys went unnoticed.
- **nvf as a thin wrapper around the existing Lua** (parity first). Rejected: you pay the migration cost and get none of the benefit.
- **Re-select plugins in the same change** (e.g. blink-cmp). Deferred to #412, so that a regression can be traced to either the framework or the plugin choice.
- **Editor only for `dev` users, nano for the rest.** Rejected: helping a family member edit a file should use the same tool.
- **All treesitter grammars, as before.** Rejected now that the Editor reaches every host: the language list is curated and reviewable instead.

## Consequences

- **Plugin versions no longer follow `nixpkgs`.** nvf pins most plugins in its own source list, so a plugin change arrives with an nvf bump, not a nixpkgs bump. Revert the `nvf` entry in `flake.lock` to roll one back.
- Every host, including bunyip and arcade, now carries a configured neovim with treesitter grammars in its closure. The `dev` layer adds LSP servers on bunyip as well (ADR-0026 keeps `dev` ungated). Measured at adoption: the Editor alone is about 210 MiB; with the dev layer it is about 5.1 GiB, which grew the bunyip system closure from 9.7 to 13.2 GiB. The largest pieces are clang-tools (about 2 GiB: clangd, clang-format, clang-tidy) and rustfmt (about 1.7 GiB, because it pulls a full rustc; rust-analyzer itself is about 170 MiB). Setting `rust.format.enable = false` in `dev.nix` is the cheapest lever if that cost starts to matter.
- C# and TypeScript/HTML/CSS are highlight-only. Enabling their LSP (C# pulls a .NET SDK) is a one-line change in `dev.nix`, deferred until there's a project that needs it.
- Anything that launches an editor must take the Editor package from the nvf module. It must not interpolate `pkgs.neovim`, which is a different, unconfigured derivation.
