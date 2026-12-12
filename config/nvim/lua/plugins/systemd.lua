-- systemd unit files: systemd-lsp (JFryy/systemd-lsp) gives completion,
-- hover docs and diagnostics. nvim-lspconfig ships its `systemd_lsp` config
-- (filetype `systemd`, which Neovim sets for units under a systemd/ path,
-- Quadlet's containers/systemd/ included); Mason installs the binary.
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        systemd_lsp = {},
      },
    },
  },
}
