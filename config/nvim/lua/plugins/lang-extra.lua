-- Language additions LazyVim's extras do not cover: Fennel, Clojure, Python tests.
return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = {
        "fennel",
      },
    },
  },
  {
    "nvim-neotest/neotest",
    optional = true,
    dependencies = {
      "nvim-neotest/neotest-python",
    },
    opts = {
      adapters = {
        ["neotest-python"] = {
          -- Here you can specify the settings for the adapter, i.e.
          -- runner = "pytest",
          -- python = ".venv/bin/python",
          -- No idea why this is not default and so hard to figure out
          dap = { justMyCode = false },
        },
      },
    },
  },
  {
    "Olical/nfnl",
    ft = "fennel",
  },
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      vim.list_extend(opts.ensure_installed, {
        -- Could likely do ths a bit cleaner using "neovim/nvim-lspconfig" opts
        "clojure-lsp", -- TODO: Still not covered by Clojure Extra?
      })
    end,
  },
  { "nvim-mini/mini.test", version = false },
  {
    "stevearc/conform.nvim",
    opts = {
      formatters_by_ft = {
        ["clojure"] = { "cljfmt" },
      },
    },
  },
}
