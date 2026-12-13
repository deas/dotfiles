-- Obsidian vaults present on THIS machine. obsidian.nvim's setup() raises
-- FileNotFoundError on a workspace whose path is missing, which leaves its
-- client unset and makes render-markdown's conflict probe throw an exception
-- (`:checkhealth render-markdown`). These dotfiles are shared across machines,
-- so vaults are per-machine state rather than a constant: discover the ones that
-- exist, and skip the plugin entirely where there are none.
local obsidian_vaults = {}
for _, name in ipairs({ "personal", "work" }) do
  local path = vim.fn.expand("~/vaults/" .. name)
  if vim.uv.fs_stat(path) then
    obsidian_vaults[#obsidian_vaults + 1] = { name = name, path = path }
  end
end

return {
  {
    -- Nothing here is written in LaTeX, so the renderer's latex path can only
    -- ever report what it is missing: the `latex` treesitter parser, utftex /
    -- latex2text, and tectonic or pdflatex. Turning it off is the honest fix —
    -- the alternative is installing a ~100MB toolchain to render math no file
    -- in this config's projects contains.
    "MeanderingProgrammer/render-markdown.nvim",
    opts = { latex = { enabled = false } },
  },
  {
    "saxon1964/neovim-tips",
    version = "*", -- Only update on tagged releases
    dependencies = {
      "MunifTanjim/nui.nvim",
      -- OPTIONAL: Choose your preferred markdown renderer (or omit for raw markdown)
      "MeanderingProgrammer/render-markdown.nvim", -- Clean rendering
      -- OR: "OXY2DEV/markview.nvim", -- Rich rendering with advanced features
    },
    opts = {
      -- OPTIONAL: Location of user defined tips (default value shown below)
      user_file = vim.fn.stdpath("config") .. "/neovim_tips/user_tips.md",
      -- OPTIONAL: Prefix for user tips to avoid conflicts (default: "[User] ")
      user_tip_prefix = "[User] ",
      -- OPTIONAL: Show warnings when user tips conflict with builtin (default: true)
      warn_on_conflicts = true,
      -- OPTIONAL: Daily tip mode (default: 1)
      -- 0 = off, 1 = once per day, 2 = every startup
      daily_tip = 1,
      -- OPTIONAL: Bookmark symbol (default: "🌟 ")
      bookmark_symbol = "🌟 ",
    },
    -- TODO Key mappings conflicts with lazyvim notifications
    --[[
    init = function()
      -- OPTIONAL: Change to your liking or drop completely
      -- The plugin does not provide default key mappings, only commands
      local map = vim.keymap.set
      map("n", "<leader>nto", ":NeovimTips<CR>", { desc = "Neovim tips", noremap = true, silent = true })
      map("n", "<leader>nte", ":NeovimTipsEdit<CR>", { desc = "Edit your Neovim tips", noremap = true, silent = true })
      map("n", "<leader>nta", ":NeovimTipsAdd<CR>", { desc = "Add your Neovim tip", noremap = true, silent = true })
      map("n", "<leader>nth", ":help neovim-tips<CR>", { desc = "Neovim tips help", noremap = true, silent = true })
      map("n", "<leader>ntr", ":NeovimTipsRandom<CR>", { desc = "Show random tip", noremap = true, silent = true })
      map("n", "<leader>ntp", ":NeovimTipsPdf<CR>", { desc = "Open Neovim tips PDF", noremap = true, silent = true })
    end,
    ]]
  },
  {
    "obsidian-nvim/obsidian.nvim", -- community fork; epwalsh/obsidian.nvim is unmaintained
    version = "*", -- recommended, use latest release instead of latest commit
    lazy = true,
    ft = "markdown",
    -- Replace the above line with this if you only want to load obsidian.nvim for markdown files in your vault:
    -- event = {
    --   -- If you want to use the home shortcut '~' here you need to call 'vim.fn.expand'.
    --   -- E.g. "BufReadPre " .. vim.fn.expand "~" .. "/my-vault/*.md"
    --   -- refer to `:h file-pattern` for more examples
    --   "BufReadPre path/to/my-vault/*.md",
    --   "BufNewFile path/to/my-vault/*.md",
    -- },
    enabled = #obsidian_vaults > 0,
    dependencies = {
      -- Required.
      "nvim-lua/plenary.nvim",

      -- see below for full list of optional dependencies 👇
    },
    opts = {
      workspaces = obsidian_vaults,
      -- render-markdown.nvim is this config's markdown renderer, so obsidian's
      -- own UI would decorate the same buffers a second time — the conflict its
      -- healthcheck reports, and which it asks to be resolved exactly this way.
      ui = { enable = false },
    },
  },
}
