return {
  { "nvim-mini/mini.pairs", enabled = false },
  { "junegunn/fzf" },
  { "junegunn/fzf.vim" },
  {
    "nvim-treesitter/nvim-treesitter",
    -- Added to the parsers that LazyVim and its enabled extras already install.
    opts = {
      ensure_installed = {
        -- Not the LazyVim erlang extra: it also enables erlangls, which needs a local Erlang.
        "erlang",
        "make",
        "perl",
        "phpdoc",
        "pod",
        "proto",
        "puppet",
        "sql",
        "textproto",
        "zsh",
      },
    },
  },
  {
    "yowcow/partial.nvim",
    opts = {
      json = { "jq", "." },
      sql = { "sql-formatter", "--config", vim.fn.expand("~/.config/sql-formatter/config.json") },
      sqlfmt = { "vacuum", "--", "sqlfmt", "--no-jinjafmt", "--quiet", "--safe", "-" },
      xml = { "xmllint", "--format", "-" },
      yaml = { "yamlfmt", "-in" },
    },
  },
  {
    "stevearc/conform.nvim",
    opts = {
      formatters_by_ft = {
        perl = { "perltidy" },
        php = { "phpcbf" },
        -- sql = { "sqlfmt" },
      },
    },
  },
}
