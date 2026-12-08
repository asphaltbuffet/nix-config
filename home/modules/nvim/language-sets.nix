# home/modules/nvim/language-sets.nix
# Which languages the Editor highlights (every user) and which the dev layer
# adds LSP + formatting for (ADR-0029). Plain data, not a module. Names are
# nvf `vim.languages.<name>` keys. Every `dev` entry must also be in `editor`.
# Fortran has no nvf module: see languages.nix (grammar) and dev.nix (fortls).
{
  editor = [
    "bash"
    "clang"
    "csharp"
    "css"
    "docker"
    "go"
    "html"
    "json"
    "just"
    "lua"
    "make"
    "markdown"
    "nix"
    "python"
    "rust"
    "sql"
    "tex"
    "toml"
    "tsx"
    "typescript"
    "typst"
    "yaml"
    "zsh"
  ];

  dev = [
    "bash"
    "clang"
    "go"
    "lua"
    "nix"
    "python"
    "rust"
    "tex"
    "typst"
  ];
}
