-- Reviewing changes: CodeDiff (<leader>gR) and difftastic.
return {
  {
    "esmuellert/vscode-diff.nvim",
    dependencies = { "MunifTanjim/nui.nvim" },
    cmd = "CodeDiff",
    keys = {
      -- Explorer of the changed files, working tree vs HEAD: review an agent's edits.
      { "<leader>gR", "<cmd>CodeDiff<cr>", desc = "Review Changes (CodeDiff)" },
    },
  },
  {
    "ahkohd/difft.nvim",
    config = function()
      require("difft").setup()
    end,
  },
}
