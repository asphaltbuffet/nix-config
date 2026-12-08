-- Headless smoke test for the Editor (ADR-0029).
-- Run via `just nvim-smoke [host] [user] [profile]`; profile is "dev" or "editor".
-- Exits 0 with "smoke ok (<profile>)" or 1 with one "FAIL: ..." line per failure.
local PROFILE = os.getenv("NVIM_SMOKE_PROFILE") or "dev"
local failures = {}

local function check(name, ok, detail)
  if not ok then
    table.insert(failures, "FAIL: " .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
  end
end

local function mapped(lhs, mode)
  return next(vim.fn.maparg(lhs, mode or "n", false, true)) ~= nil
end

-- Report every leader key that is a strict prefix of another in `lhss`:
-- Neovim would wait out timeoutlen on it, or one key silently shadows the other.
local function check_no_prefix_shadow(lhss, label)
  for _, a in ipairs(lhss) do
    if a:sub(1, 1) == "," then
      for _, b in ipairs(lhss) do
        if b ~= a and b:sub(1, #a) == a then
          check("no prefix shadow (" .. label .. ")", false, a .. " is a prefix of " .. b)
        end
      end
    end
  end
end

local function normal_lhss(buf)
  local maps = buf and vim.api.nvim_buf_get_keymap(buf, "n") or vim.api.nvim_get_keymap("n")
  return vim.tbl_map(function(m) return m.lhs end, maps)
end

check("running nvim >= 0.11", vim.fn.has("nvim-0.11") == 1)

-- Options
check("leader is comma", vim.g.mapleader == ",", vim.g.mapleader)
check("smart case search", vim.o.ignorecase and vim.o.smartcase)
check("persistent undo", vim.o.undofile)
check("scrolloff 3", vim.o.scrolloff == 3, vim.o.scrolloff)
check("expandtab, 4 wide", vim.o.expandtab and vim.o.shiftwidth == 4 and vim.o.tabstop == 4)
check("relative + absolute numbers", vim.o.number and vim.o.relativenumber)
check("mouse all modes", vim.o.mouse == "a", vim.o.mouse)
check("clipboard unnamedplus", vim.o.clipboard == "unnamedplus", vim.o.clipboard)
check(":FixWhitespace exists", vim.fn.exists(":FixWhitespace") == 2)
check("W abbreviates to w", vim.fn.maparg("W", "c", true) == "w", vim.fn.maparg("W", "c", true))

vim.cmd("enew")
vim.bo.filetype = "go"
check("go buffers use tabs", not vim.bo.expandtab)
vim.bo.filetype = "python"
check("python colorcolumn 79", vim.wo.colorcolumn == "79", vim.wo.colorcolumn)
vim.bo.filetype = "markdown"
check("markdown spell on", vim.wo.spell)
vim.bo.filetype = "make"
check("make buffers use tabs", not vim.bo.expandtab)
vim.cmd("bwipeout!")

-- Theme and plugins
check("colorscheme oxocarbon", vim.g.colors_name == "oxocarbon", vim.g.colors_name)
check("dark background", vim.o.background == "dark", vim.o.background)
for _, mod in ipairs({ "telescope", "nvim-tree", "gitsigns", "which-key", "flash", "nvim-surround",
                       "nvim-autopairs", "Comment", "lualine", "ibl", "todo-comments", "cmp", "luasnip" }) do
  check("plugin loads: " .. mod, (pcall(require, mod)))
end
check("telescope fzf extension", (pcall(function() require("telescope").extensions.fzf.native_fzf_sorter() end)))
check("easy-align present", vim.fn.exists(":EasyAlign") == 2)
check("unimpaired present", mapped("]q"))
check("lastplace present", (pcall(require, "nvim-lastplace")))
check("surround uses ys", mapped("ys"))

-- Keymaps
for _, lhs in ipairs({ ",h", ",v", "<C-J>", "<Tab>", "<S-Tab>", ",x", ",w", ",z", ",q", ",c", "YY", "XX", ",p",
                       ",<Space>", ",sh", ",.", ",j", ",k", "s", "<F2>", "<F3>", ",ff", ",fg", ",fb", ",fc",
                       ",gs", ",gb", ",tdq", "ga" }) do
  check("mapped: " .. lhs, mapped(lhs))
end
check("mapped: visual J", mapped("J", "x"))
check("mapped: visual ga", mapped("ga", "x"))
for _, lhs in ipairs({ ",e", ",b", ",f", ",y", ",af", ",t", ",tg", ",hs" }) do
  check("not mapped: " .. lhs, not mapped(lhs))
end

-- Flash keeps nvf's defaults (ADR-0029): besides s, it deliberately takes normal S
-- (treesitter select; replaces built-in substitute-line), visual/op-pending R and
-- op-pending r.
check("flash on normal S", mapped("S"))
check("flash on visual R", mapped("R", "x"))
check("flash on op-pending r", mapped("r", "o"))
check("flash on op-pending R", mapped("R", "o"))

check_no_prefix_shadow(normal_lhss(), "global")

-- Editor languages (treesitter parsers present for every profile)
for _, lang in ipairs({ "nix", "bash", "yaml", "toml", "json", "markdown", "lua", "go", "python", "rust",
                        "c", "cpp", "c_sharp", "sql", "html", "css", "typescript", "tsx", "make",
                        "dockerfile", "just", "latex", "typst", "fortran" }) do
  local ok, res = pcall(vim.treesitter.language.add, lang)
  check("treesitter parser: " .. lang, ok and res ~= false and res ~= nil, res)
end
vim.cmd("enew")
vim.bo.filetype = "nix"
check("treesitter highlighting active for nix", vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] ~= nil)
vim.cmd("bwipeout!")

-- dev layer: LSP servers and formatters; Editor-only users get none
local dev_servers = { "gopls", "nixd", "pyright", "lua-language-server", "rust-analyzer", "clangd",
                      "bash-language-server", "texlab", "tinymist", "fortls" }
local highlight_only_servers = { "csharp_ls", "typescript-language-server", "yaml-language-server", "marksman",
                                 "taplo", "vscode-json-language-server", "superhtml", "vscode-css-language-server",
                                 "sqls", "just-lsp", "docker-language-server" }
if PROFILE == "dev" then
  for _, s in ipairs(dev_servers) do
    check("LSP enabled: " .. s, vim.lsp.is_enabled(s))
  end
  local gopls = vim.lsp.config.gopls or {}
  local hints = (((gopls.settings or {}).gopls or {}).hints or {})
  check("gopls parameterNames hints", hints.parameterNames == true)
  check("inlay hints toggle ,li", mapped(",li"))
  -- Format must work even when no LSP attaches (e.g. gopls can't find `go`).
  local fmt = vim.fn.maparg(",lf", "n", false, true)
  check("global format key ,lf", next(fmt) ~= nil and fmt.buffer == 0)

  -- nvf's ,l* LSP keys are buffer-local on LspAttach: open a real Nix file, wait
  -- for nixd, and scan global + buffer-local keys together.
  vim.cmd("edit " .. vim.fn.fnameescape(vim.fn.getcwd() .. "/home/modules/nvim/dev.nix"))
  local attached = vim.wait(20000, function() return #vim.lsp.get_clients({ bufnr = 0 }) > 0 end, 200)
  check("nixd attaches to a .nix file", attached)
  if attached then
    check("buffer-local LSP key ,la", next(vim.fn.maparg(",la", "n", false, true)) ~= nil)
    check_no_prefix_shadow(vim.list_extend(normal_lhss(), normal_lhss(0)), "global + LSP buffer")
  end
  vim.cmd("bwipeout!")

  local has_conform, conform = pcall(require, "conform")
  check("conform loads", has_conform)
  if has_conform then
    vim.cmd("enew")
    vim.bo.filetype = "go"
    local go = vim.tbl_map(function(f) return f.name end, conform.list_formatters_to_run(0))
    check("go formatters goimports→gofumpt", vim.deep_equal(go, { "goimports", "gofumpt" }), table.concat(go, ","))
    vim.bo.filetype = "python"
    local py = vim.tbl_map(function(f) return f.name end, conform.list_formatters_to_run(0))
    check("python formatters ruff organize→format", vim.deep_equal(py, { "ruff-organize-imports", "ruff" }),
          table.concat(py, ","))
    vim.cmd("bwipeout!")
  end
else
  for _, s in ipairs(dev_servers) do
    check("LSP disabled for Editor-only user: " .. s, not vim.lsp.is_enabled(s))
  end
  check("no formatter plugin for Editor-only user", not pcall(require, "conform"))
end
for _, s in ipairs(highlight_only_servers) do
  check("highlight-only, no LSP: " .. s, not vim.lsp.is_enabled(s))
end

-- ── report
if #failures > 0 then
  io.stderr:write(table.concat(failures, "\n") .. "\n")
  vim.cmd("cquit 1")
else
  io.stdout:write("smoke ok (" .. PROFILE .. ")\n")
  vim.cmd("qall!")
end
