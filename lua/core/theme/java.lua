local M = {}

function M.setup(colors)
  vim.api.nvim_set_hl(0, "@lsp.type.decorator.java", { fg = colors.yellow })
  vim.api.nvim_set_hl(0, "@lsp.type.decorator.kotlin", { fg = colors.yellow })
  vim.api.nvim_set_hl(0, "ktAnnotation", { fg = colors.fg })
end

return M
