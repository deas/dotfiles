-- systemd unit files: systemd-lsp (JFryy/systemd-lsp) gives completion,
-- hover docs and diagnostics. nvim-lspconfig ships its `systemd_lsp` config
-- (filetype `systemd`, which Neovim sets for units under a systemd/ path,
-- Quadlet's containers/systemd/ included); Mason installs the binary.
--
-- nvim-lint adds `systemd-analyze verify`, systemd's own parser, so it also
-- catches what the LSP's directive list cannot (a bad `OnCalendar=` value).
-- It reads the file on disk: results follow the last save. Only `file:line:`
-- messages are kept, so whole-unit complaints such as "Command … is not
-- executable" (an ExecStart= binary absent on this profile) are dropped, and
-- so are lines about sibling units verify loads (a timer's .service).
-- Saving a user unit reloads the user manager, so a unit edited in the repo
-- (rcm links it into ~/.config/systemd/user) takes effect without a manual
-- `systemctl --user daemon-reload`. Edit there, not with `systemctl --user
-- edit --full`: that replaces the rcm symlink with a regular file and the
-- repo copy never changes. Quadlet files need the reload too: its generator
-- runs on it. `*` in an autocmd pattern also matches `/`, so drop-in
-- directories (foo.service.d/) are covered. Repo paths of other profiles'
-- units match as well; a reload then is harmless.
vim.api.nvim_create_autocmd("BufWritePost", {
  group = vim.api.nvim_create_augroup("systemd_user_reload", { clear = true }),
  pattern = { "*/systemd/user/*", "*/containers/systemd/*" },
  callback = function()
    if vim.fn.executable("systemctl") == 0 then
      return
    end
    vim.system({ "systemctl", "--user", "daemon-reload" }, { text = true }, function(r)
      if r.code ~= 0 then
        vim.schedule(function()
          vim.notify("systemctl --user daemon-reload failed: " .. vim.trim(r.stderr or ""), vim.log.levels.WARN)
        end)
      end
    end)
  end,
})

local unit_types = {
  service = true, socket = true, timer = true, path = true, mount = true,
  automount = true, swap = true, target = true, slice = true, scope = true,
}

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        systemd_lsp = {},
      },
    },
  },

  {
    "mfussenegger/nvim-lint",
    opts = {
      linters_by_ft = {
        systemd = { "systemd-analyze" },
      },
      linters = {
        -- verify refuses Quadlet files (.container, …) and drop-in .conf
        -- files ("Failed to prepare filename"); skip all but real units.
        ["systemd-analyze"] = {
          condition = function(ctx)
            return unit_types[ctx.filename:match("%.(%w+)$") or ""] == true
          end,
        },
      },
    },
  },
}
