-- Fennel and Lua, interactively: Conjure evaluates Fennel (through its
-- bundled nfnl) and Lua inside this Neovim; nfnl compiles *.fnl to *.lua on
-- save under a trusted .nfnl.fnl; fennel-ls is the Fennel language server.
--
-- Conjure is also what LazyVim's lang.clojure extra brings on `desktop`; the
-- specs merge. Conjure only attaches to the filetypes listed here (its own
-- default also covers python, rust, sql, ruby, … and starts their REPLs).
vim.g["conjure#filetypes"] = { "clojure", "fennel", "lua" }

-- Conjure maps K (doc) and gd (definition) in every buffer it attaches to,
-- shadowing LSP hover and go-to-definition. Keep the LSP ones in Fennel and
-- Lua; Conjure reads these buffer flags when it sets up the buffer.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("fennel_conjure_keys", { clear = true }),
  pattern = { "fennel", "lua" },
  callback = function(ev)
    vim.b[ev.buf]["conjure#mapping#doc_word"] = false
    vim.b[ev.buf]["conjure#mapping#def_word"] = false
  end,
})

return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "fennel" } },
  },

  {
    "Olical/conjure",
    ft = { "fennel", "lua" },
  },

  {
    "Olical/nfnl",
    ft = "fennel",
  },

  -- fennel-ls from Mason, pinned: the Mason registry (2026-12) still points
  -- at 0.2.1-1, LuaRocks has 0.2.4-1. A versioned entry only installs when
  -- the package is missing, so LazyVim must not queue the unversioned name
  -- first: mason = false keeps fennel_ls out of its install list, and
  -- LazyVim then enables the server itself (Mason's bin dir is on PATH).
  -- Until the registry catches up, :Mason offers 0.2.1-1 as an "update":
  -- updating all there downgrades it. Drop the pin once the registry passes it.
  {
    "mason-org/mason-lspconfig.nvim",
    opts = { ensure_installed = { "fennel_ls@0.2.4-1" } },
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        fennel_ls = { mason = false },
        -- the other Fennel server, which Mason also offers: one is enough
        fennel_language_server = { enabled = false },
      },
    },
  },
}
