-- Omarchy's current theme as a lazy.nvim spec. Read from this login's $HOME
-- at load time rather than tracked as a symlink: an absolute link target
-- names one user, and every other login on a desktop gets an unreadable link.
-- Must stay `plugins.theme`: omarchy-theme-hotreload.lua re-requires it.
local path = vim.fn.expand("~/.local/state/omarchy/current/theme/neovim.lua")
if vim.uv.fs_stat(path) then
  return dofile(path)
end
return {}
