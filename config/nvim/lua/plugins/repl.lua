-- Send code from a buffer to a REPL running in a terminal split (yarepl.nvim).
-- For plain Lua, Fennel and Hyprland's Lua; Conjure (plugins/fennel.lua)
-- stays the way to evaluate inside this Neovim.
--
-- REPLs are named, not tied to a filetype, so one Lua buffer can talk to
-- `lua`, `luajit`, `hyprctl repl` (desktop) or `hyprctl-remote repl` (node,
-- through hyprctl-gate). A REPL is offered only where its command exists.
--
-- Sending goes line by line, as these REPLs read input: in lua and luajit a
-- `local` on one line is gone on the next (fennel's REPL keeps it). "Source"
-- instead writes the code to a temp file and runs it as one chunk (dofile),
-- so locals hold. hypr_remote cannot source:
-- the temp file is on this machine, the Lua state on the desktop.
--
-- Keys, under <leader>j (free in LazyVim and its extras used here):
--   <leader>jo  start a REPL (pick one) and attach this buffer to it
--   <leader>jh  focus / hide the attached REPL
--   <leader>jl  send line          <leader>js{motion}, visual <leader>js  send
--   <leader>jf{motion}, visual <leader>jf  source as one chunk
--   <leader>jq  close the REPL

local function metas()
  local m = {}
  local function add(name, cmd, source_syntax)
    local exe = type(cmd) == "table" and cmd[1] or cmd
    if vim.fn.executable(exe) == 1 then
      m[name] = { cmd = cmd, formatter = "trim_empty_lines", source_syntax = source_syntax }
    end
  end
  add("lua", "lua", 'dofile("{{file}}")')
  add("luajit", "luajit", 'dofile("{{file}}")')
  add("fennel", "fennel", '((. (require :fennel) :dofile) "{{file}}")')
  add("hypr", { "hyprctl", "repl" }, 'dofile("{{file}}")')
  add("hypr_remote", { "hyprctl-remote", "repl" }, nil)
  return m
end

return {
  {
    "milanglacier/yarepl.nvim",
    event = "VeryLazy",
    config = function()
      require("yarepl").setup({ metas = metas() })

      -- <Plug> maps must be recursive (remap = true).
      local function map(mode, lhs, plug, desc)
        vim.keymap.set(mode, lhs, plug, { remap = true, desc = desc })
      end
      map("n", "<leader>jo", "<cmd>Yarepl! start<cr>", "Start REPL, attach buffer")
      map("n", "<leader>jh", "<Plug>(yarepl-hide-or-focus)", "Focus/hide REPL")
      map("n", "<leader>jl", "<Plug>(yarepl-send-line)", "Send line")
      map("n", "<leader>js", "<Plug>(yarepl-send-operator)", "Send motion")
      map("x", "<leader>js", "<Plug>(yarepl-send-visual)", "Send selection")
      map("n", "<leader>jf", "<Plug>(yarepl-source-operator)", "Source motion as one chunk")
      map("x", "<leader>jf", "<Plug>(yarepl-source-visual)", "Source selection as one chunk")
      map("n", "<leader>jq", "<Plug>(yarepl-close)", "Close REPL")
    end,
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>j", group = "repl", mode = { "n", "x" } } } },
  },
}
