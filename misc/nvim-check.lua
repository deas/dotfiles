-- Headless check of the linked nvim config, run by `just nvim-check` as
--   nvim --headless --cmd "luafile misc/nvim-check.lua"
-- --cmd runs this before init.lua, so it sees every error the config raises.
-- Exits 1 on any startup error, else 0; prints a filtered :checkhealth either
-- way. Lives in misc/ (rcm-excluded) so it is never linked into ~/.config/nvim.

local errors = {}

-- Errors LazyVim and lazy.nvim report (e.g. a spec that fails to load) go
-- through vim.notify, and are deferred, so not all reach :messages in time.
local notify = vim.notify
vim.notify = function(msg, level, opts)
  if (level or vim.log.levels.INFO) >= vim.log.levels.ERROR then
    errors[#errors + 1] = "notify: " .. tostring(msg):match("[^\n]*")
  end
  return notify(msg, level, opts)
end

local function out(s)
  io.stdout:write(s .. "\n")
end

local function message_errors()
  local found = {}
  for line in vim.fn.execute("messages"):gmatch("[^\n]+") do
    if line:match("^E%d+:") or line:match("^Error") or line:match("^Failed to") then
      found[#found + 1] = "messages: " .. line
    end
  end
  return found
end

-- Only the ERROR lines of :checkhealth, each prefixed with its section name.
-- :checkhealth runs async; it sets filetype=checkhealth on its buffer last.
local function health_errors()
  vim.cmd("silent checkhealth")
  local buf = vim.api.nvim_get_current_buf()
  if not vim.wait(120000, function()
    return vim.bo[buf].filetype == "checkhealth"
  end, 200) then
    return { "checkhealth did not finish within 120s" }
  end
  local section, after_rule, found = "?", false, {}
  for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    if after_rule then
      section = line:match("^([^:]+):") or section
    elseif line:match("ERROR") then
      found[#found + 1] = section .. ": " .. vim.trim(line:gsub("^%- ❌ ", ""))
    end
    after_rule = line:match("^==+$") ~= nil
  end
  return found
end

-- LazyVim buffers early notifications and replays them through whatever
-- vim.notify is by then (snacks' notifier, once VeryLazy has fired), which
-- bypasses the wrapper above and :messages. Read the two places they end up.
local function stored_errors()
  local found = {}
  local ok, Config = pcall(require, "lazy.core.config")
  if ok and Config.spec then
    for _, n in ipairs(Config.spec.notifs or {}) do
      if n.level >= vim.log.levels.ERROR then
        found[#found + 1] = "lazy spec: " .. n.msg:match("[^\n]*")
      end
    end
  end
  local has_snacks, history = pcall(function()
    return Snacks.notifier.get_history({ filter = "error" })
  end)
  if has_snacks then
    for _, n in ipairs(history) do
      found[#found + 1] = "snacks notifier: " .. tostring(n.msg):match("[^\n]*")
    end
  end
  return found
end

local function finish()
  vim.list_extend(errors, stored_errors())
  vim.list_extend(errors, message_errors())

  out("== :checkhealth ERROR lines (reported, do not fail the check)")
  local health = health_errors()
  for _, line in ipairs(health) do
    out("  " .. line)
  end
  if #health == 0 then
    out("  none")
  end

  if #errors > 0 then
    out("== startup errors")
    for _, e in ipairs(errors) do
      out("  " .. e)
    end
    out("== :messages")
    out(vim.fn.execute("messages"))
    out("nvim-check: FAIL (" .. #errors .. " startup error(s))")
    vim.cmd("cquit 1")
  end
  out("nvim-check: ok")
  vim.cmd("qall!")
end

vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    -- lazy.nvim fires VeryLazy on UIEnter, which a headless nvim never gets;
    -- fire it so the plugins and LazyVim config loaded on it are checked too.
    vim.api.nvim_exec_autocmds("User", { pattern = "VeryLazy", modeline = false })
    -- Let deferred notifications and scheduled setup run before collecting.
    vim.defer_fn(finish, 3000)
  end,
})
