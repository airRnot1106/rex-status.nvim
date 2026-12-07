local M = {}

local ESC = "\27"
local ST = ESC .. "\\"
local QUERY_REPLY = ESC
  .. "]7501;?:states=idle,working,done,blocked,error:kinds=permission,question,auth"
  .. ST

---@type table<integer, "reported" | "closed">
local terminals = {}

local function send(payload)
  vim.api.nvim_ui_send(ESC .. "]7501;" .. payload .. ST)
end

local function record_id(buf)
  return "nvim" .. buf
end

local function nest_under_buffer(payload, buf)
  local id = record_id(buf)
  if payload:find("id=", 1, true) then
    return (payload:gsub("id=([^:]*)", "id=" .. id .. "/%1", 1))
  end
  return payload .. ":id=" .. id
end

local function clear(buf)
  if terminals[buf] == "reported" then
    send("state=clear:id=" .. record_id(buf))
  end
end

function M.enable()
  local group = vim.api.nvim_create_augroup("rex-status", {})

  vim.api.nvim_create_autocmd("TermOpen", {
    group = group,
    callback = function(ev)
      -- Late reports from the buffer's previous program are already queued and must still be dropped
      vim.schedule(function()
        if terminals[ev.buf] == "closed" then
          terminals[ev.buf] = nil
        end
      end)
    end,
  })

  vim.api.nvim_create_autocmd("TermRequest", {
    group = group,
    callback = function(ev)
      local payload = ev.data.sequence:match("^" .. ESC .. "%]7501;(.*)$")
      if not payload or terminals[ev.buf] == "closed" then
        return
      end
      if vim.startswith(payload, "?") then
        -- The program may exit before its query is handled
        pcall(vim.api.nvim_chan_send, vim.bo[ev.buf].channel, QUERY_REPLY)
        return
      end
      terminals[ev.buf] = "reported"
      send(nest_under_buffer(payload, ev.buf))
    end,
  })

  vim.api.nvim_create_autocmd("TermClose", {
    group = group,
    callback = function(ev)
      clear(ev.buf)
      terminals[ev.buf] = "closed"
    end,
  })

  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    callback = function(ev)
      clear(ev.buf)
      terminals[ev.buf] = nil
    end,
  })

  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      for buf in pairs(terminals) do
        clear(buf)
      end
    end,
  })
end

return M
