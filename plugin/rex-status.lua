if vim.g.loaded_rex_status or not vim.env.REX_BLOCK then
  return
end
vim.g.loaded_rex_status = true

require("rex-status").enable()
