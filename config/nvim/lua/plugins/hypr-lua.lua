-- Hyprland Lua config (~/.config/hypr/*.lua): lua_ls completion, hover and
-- signatures for the `hl.*` API from the stubs Hyprland ships, and omarchy's
-- `o` helper as a known global.
--
-- Why not a .luarc.json in tag-desktop/config/hypr: rcm does not link dotfiles
-- nested in a directory, so it would never reach ~/.config/hypr.
--
-- A .lua file whose directory is `config/hypr` (~/.config/hypr, or
-- tag-*/config/hypr in the dotfiles repo) gets its own lua_ls root there, and
-- that client gets the extra settings. Every other Lua buffer keeps lspconfig's
-- root markers. Without a stubs dir (a node) this does nothing.
--
-- vim.g.hypr_stubs overrides the stubs dir (default: the first that exists of
-- /usr/share/hypr/stubs and NixOS's /run/current-system/sw/share/hypr/stubs).

local function stubs_dir()
  local candidates = { vim.g.hypr_stubs, "/usr/share/hypr/stubs", "/run/current-system/sw/share/hypr/stubs" }
  for _, dir in pairs(candidates) do
    if type(dir) == "string" and vim.fn.isdirectory(dir) == 1 then
      return dir
    end
  end
end

local function is_hypr_dir(dir)
  -- ~/.config/hypr, or config/hypr in the repo
  return dir ~= nil and dir:match("/%.?config/hypr$") ~= nil
end

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        lua_ls = {
          root_dir = function(bufnr, on_dir)
            local name = vim.api.nvim_buf_get_name(bufnr)
            if stubs_dir() and name ~= "" then
              -- The buffer name keeps the symlink path (~/.config/hypr/...);
              -- the real path is the repo's tag-desktop/config/hypr/....
              for _, path in ipairs({ name, vim.uv.fs_realpath(name) }) do
                local dir = vim.fs.dirname(path)
                if is_hypr_dir(dir) then
                  return on_dir(dir)
                end
              end
            end
            -- nil: vim.lsp.start falls back to lspconfig's root_markers.
            on_dir(nil)
          end,
          before_init = function(_, config)
            local stubs = stubs_dir()
            if not (stubs and is_hypr_dir(config.root_dir)) then
              return
            end
            -- In place: the client already holds this settings table.
            local lua = config.settings.Lua or {}
            config.settings.Lua = lua
            lua.workspace = lua.workspace or {}
            lua.workspace.library = vim.list_extend(lua.workspace.library or {}, { stubs })
            lua.diagnostics = lua.diagnostics or {}
            lua.diagnostics.globals = vim.list_extend(lua.diagnostics.globals or {}, { "hl", "o" })
          end,
        },
      },
    },
  },
}
