vim.opt.rtp:prepend(vim.fn.getcwd())

local ESC = "\27"
local ST = ESC .. "\\"
local QUERY_REPLY = ESC
  .. "]7501;?:states=idle,working,done,blocked,error:kinds=permission,question,auth"
  .. ST

local sent = {}
vim.api.nvim_ui_send = function(data)
  table.insert(sent, data)
end

local function osc(payload)
  return ESC .. "]7501;" .. payload .. ST
end

local function run_status_program(reports, scroll_lines, reuse_buffer)
  local reply_file = vim.fn.tempname()
  local lines = {
    "stty raw -echo",
    "printf '\\033]7501;?\\033\\\\'",
    ("dd bs=1 count=%d of=%s </dev/tty 2>/dev/null & pid=$!"):format(#QUERY_REPLY, reply_file),
    "sleep 1; kill $pid 2>/dev/null",
  }
  if scroll_lines then
    table.insert(lines, ("seq 1 %d"):format(scroll_lines))
  end
  for _, payload in ipairs(reports) do
    table.insert(lines, ("printf '\\033]%s\\033\\\\'"):format(payload))
  end
  if not scroll_lines then
    table.insert(lines, "sleep 0.2")
  end

  if reuse_buffer then
    vim.bo.modified = false
  else
    vim.cmd.enew()
  end
  local buf = vim.api.nvim_get_current_buf()
  local exited = false
  vim.fn.jobstart({ "sh", "-c", table.concat(lines, "\n") }, {
    term = true,
    on_exit = function()
      exited = true
    end,
  })
  vim.wait(5000, function()
    return exited
  end)
  vim.wait(200)
  local reply = vim.uv.fs_stat(reply_file) and table.concat(vim.fn.readfile(reply_file, "b"), "\n")
    or ""
  return buf, reply
end

local failures = 0
local function check(name, got, want)
  if vim.deep_equal(got, want) then
    print("ok   " .. name)
  else
    failures = failures + 1
    print("FAIL " .. name .. "\n  got:  " .. vim.inspect(got) .. "\n  want: " .. vim.inspect(want))
  end
end

vim.env.REX_BLOCK = nil
vim.cmd.runtime("plugin/rex-status.lua")
local _, reply = run_status_program({ "7501;state=working:app=claude-code" })
check("does not answer the query outside Rex", reply, "")
check("does not forward reports outside Rex", sent, {})

vim.env.REX_BLOCK = "block:test"
vim.cmd.runtime("plugin/rex-status.lua")
sent = {}
local buf
buf, reply = run_status_program({
  "0;window title",
  "7501;state=working:app=claude-code",
  "7501;state=blocked:app=claude-code:id=task:kind=permission",
})
check("answers the query for Rex", reply, QUERY_REPLY)
check("forwards reports under the buffer ID and clears them on exit", sent, {
  osc("state=working:app=claude-code:id=nvim" .. buf),
  osc("state=blocked:app=claude-code:id=nvim" .. buf .. "/task:kind=permission"),
  osc("state=clear:id=nvim" .. buf),
})

sent = {}
buf = run_status_program({ "7501;state=working:app=claude-code" })
vim.api.nvim_buf_delete(buf, { force = true })
check("sends clear only once when the buffer is wiped", sent, {
  osc("state=working:app=claude-code:id=nvim" .. buf),
  osc("state=clear:id=nvim" .. buf),
})

run_status_program({ "7501;state=working:app=first" })
sent = {}
buf, reply = run_status_program({ "7501;state=working:app=second" }, nil, true)
check("answers the query of a program started in a closed terminal's buffer", reply, QUERY_REPLY)
check("forwards reports of a program started in a closed terminal's buffer", sent, {
  osc("state=working:app=second:id=nvim" .. buf),
  osc("state=clear:id=nvim" .. buf),
})

local closed, late = {}, false
vim.api.nvim_create_autocmd("TermClose", {
  callback = function(ev)
    closed[ev.buf] = true
  end,
})
vim.api.nvim_create_autocmd("TermRequest", {
  callback = function(ev)
    late = late or (closed[ev.buf] and vim.startswith(ev.data.sequence, ESC .. "]7501;state="))
  end,
})
-- Neovim does not guarantee that the report arrives after TermClose
for _ = 1, 5 do
  sent = {}
  run_status_program({ "7501;state=working:app=claude-code" }, 200)
  if late then
    break
  end
end
check("a report arrives after the terminal closed within 5 runs", late, true)
if late then
  check("drops reports that arrive after the terminal closed", sent, {})
end

os.exit(failures == 0 and 0 or 1)
