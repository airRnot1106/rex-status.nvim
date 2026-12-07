vim.g.verify_events = {}
local closed = {}

vim.api.nvim_create_autocmd("TermClose", {
  callback = function(ev)
    closed[ev.buf] = true
    local events = vim.g.verify_events
    table.insert(events, { event = "TermClose", buf = ev.buf })
    vim.g.verify_events = events
  end,
})

vim.api.nvim_create_autocmd("TermRequest", {
  callback = function(ev)
    local seq = ev.data.sequence
    if seq:find("^\27%]7501;") then
      local events = vim.g.verify_events
      table.insert(events, {
        event = "TermRequest",
        buf = ev.buf,
        query = seq:find("^\27%]7501;%?") ~= nil,
        after_close = closed[ev.buf] == true,
      })
      vim.g.verify_events = events
    end
  end,
})
