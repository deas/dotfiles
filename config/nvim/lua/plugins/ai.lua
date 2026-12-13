return {
  {
    "olimorris/codecompanion.nvim",
    -- branch = "v18",
    opts = {
      opts = {
        log_level = "TRACE", -- TRACE|DEBUG|ERROR|INFO
      },
      adapters = {
        acp = {
          opencode_sandbox = function()
            return require("codecompanion.adapters").extend("opencode", {
              commands = {
                -- The default uses the opencode/config.json value
                -- ~/.config/opencode/
                -- -m not supported in acp mode
                -- "-m",
                -- "opencode/minimax/minimax-m2",
                default = {
                  "opencode-sandbox",
                  -- "docker",
                  -- "run",
                  -- "-e",
                  -- "OPENROUTER_API_KEY",
                  -- "-e",
                  -- "OPENCODE_CONFIG=/opencode.jsonc",
                  -- "-v",
                  -- vim.fn.expand("~") .. "/.config/opencode/opencode.jsonc:/opencode.jsonc",
                  -- "-i",
                  -- "--rm",
                  -- "ghcr.io/sst/opencode",
                  "acp",
                },
                -- copilot_sonnet_4_5 = {
                --   "opencode",
                --   "acp",
                --   "-m",
                --   "github-copilot/claude-sonnet-4.5",
                -- },
              },
            })
          end,
        },
      },
      strategies = {
        chat = {
          -- adapter = "gemini",
          tools = {
            opts = {
              default_tools = {
                "agent",
              },
            },
          },
        },
      },
      rules = {
        conventions = {
          description = "My conventions",
          files = {
            "CONVENTIONS.md",
            -- "CLAUDE.md",
            -- "~/Code/Helpers/my_project_specific_help.md",
          },
        },
        opts = {
          chat = {
            autoload = { "conventions", "default" },
            enabled = true,
          },
        },
      },
      extensions = {
        history = {
          enabled = true,
          opts = {
            -- Keymap to open history from chat buffer (default: gh)
            keymap = "gh",
            -- Automatically generate titles for new chats
            auto_generate_title = true,
            ---On exiting and entering neovim, loads the last chat on opening chat
            continue_last_chat = false,
            ---When chat is cleared with `gx` delete the chat from history
            delete_on_clearing_chat = false,
            -- Picker interface ("telescope", "snacks" or "default")
            picker = "snacks",
            ---Enable detailed logging for history extension
            enable_logging = false,
            ---Directory path to save the chats
            dir_to_save = vim.fn.stdpath("data") .. "/codecompanion-history",
          },
        },
      },
    },
    dependencies = {
      "nvim-lua/plenary.nvim",
      "nvim-treesitter/nvim-treesitter",
      "ravitemer/codecompanion-history.nvim",
    },
  },
  {
    "Davidyz/VectorCode",
    version = "*", -- optional, depending on whether you're on nightly or release
    build = "uv tool install --upgrade vectorcode --index https://download.pytorch.org/whl/cpu --index-strategy unsafe-best-match", -- pipx upgrade fails when it is not installed already
    -- uv tool install vectorcode --index https://download.pytorch.org/whl/cpu
    -- build = "uv tool upgrade vectorcode", -- This helps keeping the CLI up-to-date
    -- PIP_INDEX_URL="https://download.pytorch.org/whl/cpu" PIP_EXTRA_INDEX_URL="https://pypi.org/simple" pipx install vectorcode
    -- build = "pipx upgrade vectorcode", -- optional but recommended. This keeps your CLI up-to-date.
    dependencies = { "nvim-lua/plenary.nvim" },
    enabled = false,
  },
}
