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

-- ── report (later tasks insert checks above this line)
if #failures > 0 then
  io.stderr:write(table.concat(failures, "\n") .. "\n")
  vim.cmd("cquit 1")
else
  io.stdout:write("smoke ok (" .. PROFILE .. ")\n")
  vim.cmd("qall!")
end
