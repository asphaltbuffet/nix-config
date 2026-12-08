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

-- Silence "unused" warnings until later tasks use these helpers.
local _ = { PROFILE, mapped }

check("running nvim >= 0.11", vim.fn.has("nvim-0.11") == 1)

-- Task 2: options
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

-- Task 3: theme and plugins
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

-- ── report (later tasks insert checks above this line)
if #failures > 0 then
  io.stderr:write(table.concat(failures, "\n") .. "\n")
  vim.cmd("cquit 1")
else
  io.stdout:write("smoke ok (" .. PROFILE .. ")\n")
  vim.cmd("qall!")
end
