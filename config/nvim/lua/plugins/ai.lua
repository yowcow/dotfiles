return {
  {
    "zbirenbaum/copilot.lua",
    cmd = "Copilot",
    event = "InsertEnter",
    opts = {
      suggestion = { enabled = false },
      panel = { enabled = false },
      filetypes = {
        markdown = true,
        help = true,
      },
    },
  },
  {
    "saghen/blink.cmp",
    optional = true,
    dependencies = { "fang2hou/blink-copilot" },
    opts = {
      sources = {
        default = { "copilot" },
        providers = {
          copilot = {
            name = "copilot",
            module = "blink-copilot",
            score_offset = 100,
            async = true,
          },
        },
      },
    },
  },
  -- {
  --   "coder/claudecode.nvim",
  --   dependencies = { "folke/snacks.nvim" },
  --   opts = {
  --     terminal = {
  --       split_width_percentage = 0.45,
  --     },
  --   },
  -- },
  -- {
  --   "marcinjahn/gemini-cli.nvim",
  --   cmd = "Gemini",
  --   -- Example key mappings for common actions:
  --   keys = {
  --     { "<leader>a/", "<cmd>Gemini toggle<cr>", desc = "Toggle Gemini CLI" },
  --     { "<leader>aa", "<cmd>Gemini ask<cr>", desc = "Ask Gemini", mode = { "n", "v" } },
  --     { "<leader>af", "<cmd>Gemini add_file<cr>", desc = "Add File to Gemini" },
  --   },
  --   dependencies = {
  --     "folke/snacks.nvim",
  --   },
  --   config = true,
  -- },
}
