vim.lsp.enable({
  "lua_ls",
  "tsc",
  "basedpyright",
  "ruff",
  "gopls",
  "clangd",
  "biome",
  "rust_analyzer",
  "dartls",
})

require("intellij-lsp").setup({
  default_sdk = vim.env.JAVA_HOME,
  colorscheme = false,
  completeopt = false,
  single_key_select = false,
  git = false,
  keymaps = { prefix = "<leader>j" },
  on_attach = function(_, bufnr)
    vim.bo[bufnr].autocomplete = false
    vim.api.nvim_buf_call(bufnr, function()
      vim.opt_local.completeopt:append({ "fuzzy", "noinsert" })
    end)
  end,
})
