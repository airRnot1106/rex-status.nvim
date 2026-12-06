if vim.g.loaded_rex_status or not vim.env.REX_BLOCK or vim.fn.has("nvim-0.12") == 0 then
  return
end
vim.g.loaded_rex_status = true

require("rex-status").enable()
