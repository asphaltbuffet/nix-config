# home/modules/nvim/keymaps.nix
# ADR-0029: personal core keys stay; plugin features use nvf's prefixed groups,
# renamed only where they would collide (smoke.lua scans for prefix collisions).
_: let
  map = mode: key: action: desc: {
    inherit mode key action desc;
    silent = true;
  };
  n = map "n";
  v = map "v";
  luaN = key: action: desc: (n key action desc) // {lua = true;};
in {
  programs.nvf.settings.vim = {
    keymaps = [
      # Splits and windows
      (n "<leader>h" ":<C-u>split<CR>" "Horizontal split")
      (n "<leader>v" ":<C-u>vsplit<CR>" "Vertical split")
      (n "<C-j>" "<C-w>j" "Window down")
      (n "<C-k>" "<C-w>k" "Window up")
      (n "<C-l>" "<C-w>l" "Window right")
      (n "<C-h>" "<C-w>h" "Window left")

      # Buffers and tabs
      (n "<Tab>" ":bnext<CR>" "Next buffer")
      (n "<S-Tab>" ":bprevious<CR>" "Previous buffer")
      (n "<leader>x" ":bnext<CR>" "Next buffer")
      (n "<leader>w" ":bnext<CR>" "Next buffer")
      (n "<leader>z" ":bprevious<CR>" "Previous buffer")
      (n "<leader>q" ":bprevious<CR>" "Previous buffer")
      (n "<leader>c" ":bd<CR>" "Close buffer")
      (n "<S-t>" ":tabnew<CR>" "New tab")

      # Clipboard
      (n "YY" ''"+y<CR>'' "Copy to clipboard")
      (n "XX" ''"+x<CR>'' "Cut to clipboard")
      (n "<leader>p" ''"+gP<CR>'' "Paste from clipboard")

      # Search
      (n "<leader><space>" ":noh<CR>" "Clear search")
      (n "n" "nzzzv" "Next match (centered)")
      (n "N" "Nzzzv" "Prev match (centered)")

      # Visual editing
      (v "<" "<gv" "Indent left")
      (v ">" ">gv" "Indent right")
      (v "J" ":m '>+1<CR>gv=gv" "Move block down")
      (v "K" ":m '<-2<CR>gv=gv" "Move block up")

      # Misc
      (n "<leader>sh" ":terminal<CR>" "Open terminal")
      (n "<leader>." ":lcd %:p:h<CR>" "Set cwd to file dir")
      ((map ["n" "x"] "ga" "<Plug>(EasyAlign)" "EasyAlign") // {noremap = false;})
      (n "<leader>fc" ":Telescope command_history<CR>" "Command history")

      # Flash: directional jumps
      (luaN "<leader>j" "function() require('flash').jump({ search = { forward = true } }) end" "Flash jump down")
      (luaN "<leader>k" "function() require('flash').jump({ search = { forward = false } }) end" "Flash jump up")
    ];

    filetree.nvimTree.mappings = {
      findFile = "<F2>";
      toggle = "<F3>";
      focus = null;
      refresh = null;
    };

    git.gitsigns.mappings = {
      blameLine = "<leader>gb";
      diffProject = "<leader>gD";
      diffThis = "<leader>gd";
      previewHunk = "<leader>gP";
      resetBuffer = "<leader>gR";
      resetHunk = "<leader>gr";
      stageBuffer = "<leader>gS";
      stageHunk = "<leader>gs";
      undoStageHunk = "<leader>gu";
      toggleBlame = "<leader>gtb";
      toggleDeleted = "<leader>gtd";
    };

    notes.todo-comments.mappings.trouble = null; # trouble.nvim isn't enabled

    autocomplete.nvim-cmp.mappings.scrollDocsUp = "<C-b>";

    binds.whichKey.register = {
      "<leader>f" = "+Find";
      "<leader>g" = "+Git";
      "<leader>gt" = "+Toggle";
      "<leader>t" = "+Todo";
      "<leader>td" = "+Todo comments";
    };
  };
}
