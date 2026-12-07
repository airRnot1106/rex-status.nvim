vim.opt.rtp:prepend(vim.fn.getcwd())

local ESC = "\27"
local QUERY = "?"
local QUERY_REPLY = ESC
  .. "]7501;?:states=idle,working,done,blocked,error:kinds=permission,question,auth"
  .. ESC
  .. "\\"

local SCENARIO = {
  {
    QUERY,
    "state=working:app=claude-code",
    "state=blocked:app=claude-code:id=task:kind=permission",
  },
  { QUERY, "state=working:app=other", "state=done:app=other" },
  { QUERY, "state=working:app=third" },
}

-- Programs started in the same buffer after the buffer's first program exited
local RESTARTED = {
  [3] = { QUERY, "state=working:app=restarted" },
}

local function messages(w, i)
  return w.b[i].restarted and RESTARTED[i] or SCENARIO[i]
end

local bufs = {}
for i = 1, #SCENARIO do
  bufs[i] = vim.api.nvim_create_buf(false, true)
end

local rex, ui_alive, replies
local function rex_apply(seq)
  local payload = seq:match("^" .. ESC .. "%]7501;(.*)" .. ESC .. "\\$")
  assert(payload, "plugin sent a sequence that is not OSC 7501: " .. vim.inspect(seq))
  local fields = {}
  for k, v in payload:gmatch("([^:=]+)=([^:]*)") do
    fields[k] = v
  end
  local id = fields.id or ""
  if fields.state == "clear" then
    for key in pairs(rex) do
      if key == id or vim.startswith(key, id .. "/") then
        rex[key] = nil
      end
    end
  else
    rex[id] = fields.state
  end
end

local delivering
local in_wipeout, wipeout_sends = false, 0
vim.api.nvim_ui_send = function(seq)
  if in_wipeout then
    wipeout_sends = wipeout_sends + 1
  end
  if ui_alive then
    rex_apply(seq)
  end
end
vim.api.nvim_chan_send = function(_, data)
  table.insert(replies, { buf = delivering, data = data })
end

local function remove_builtin_handlers_that_crash_on_synthetic_events()
  for _, group in ipairs({ "nvim.terminal", "nvim.autoread" }) do
    pcall(vim.api.nvim_clear_autocmds, { group = group })
  end
end
remove_builtin_handlers_that_crash_on_synthetic_events()

package.loaded["rex-status"] = nil
local plugin = require("rex-status")
plugin.enable()

local scheduled_on_open = {}

local function fire_term_open(i)
  local schedule = vim.schedule
  vim.schedule = function(fn)
    scheduled_on_open[i] = fn
  end
  vim.api.nvim_exec_autocmds("TermOpen", { buffer = bufs[i] })
  vim.schedule = schedule
end

local function collect_upvalues(root, skip)
  local found, seen = {}, {}
  local function walk(fn)
    for i = 1, math.huge do
      local name, value = debug.getupvalue(fn, i)
      if not name then
        break
      end
      local id = debug.upvalueid(fn, i)
      if not seen[id] then
        seen[id] = true
        if type(value) == "function" then
          walk(value)
        elseif value ~= skip and type(value) ~= "userdata" then
          table.insert(found, { fn = fn, i = i, name = name })
        end
      end
    end
  end
  walk(root)
  return found
end

local plugin_upvalues = collect_upvalues(plugin.enable, plugin)

local function plugin_state()
  local snap = {}
  for n, c in ipairs(plugin_upvalues) do
    local _, value = debug.getupvalue(c.fn, c.i)
    snap[n] = vim.deepcopy(value)
  end
  return snap
end

local function restore_plugin(snap)
  for n, c in ipairs(plugin_upvalues) do
    debug.setupvalue(c.fn, c.i, vim.deepcopy(snap[n]))
  end
end

local function initial_world()
  local w = { quit = false, b = {} }
  for i = 1, #SCENARIO do
    w.b[i] = { running = true, attached = true, ended = false, exists = true, pending = {} }
    for j = 1, #SCENARIO[i] do
      w.b[i].pending[j] = true
    end
  end
  return w
end

local function expected_id(i, msg)
  local own = msg:match("id=([^:]*)")
  return own and ("nvim" .. bufs[i] .. "/" .. own) or ("nvim" .. bufs[i])
end

local function next_events(w)
  local evs = {}
  if w.quit then
    return evs
  end
  for i, s in ipairs(w.b) do
    local b = bufs[i]
    if s.attached then
      for j in pairs(s.pending) do
        local msg = messages(w, i)[j]
        table.insert(evs, {
          describe = ("program %d's %s reaches TermRequest%s"):format(
            i,
            msg == QUERY and "query" or ("report '" .. msg .. "'"),
            s.opening and " after another program started in its buffer"
              or s.ended and " after its TermClose"
              or ""
          ),
          apply = function(nw)
            nw.b[i].pending[j] = nil
            delivering = b
            replies = {}
            vim.api.nvim_exec_autocmds(
              "TermRequest",
              { buffer = b, data = { sequence = ESC .. "]7501;" .. msg } }
            )
            delivering = nil
            if s.ended or s.opening then
              return nil
            end
            if msg == QUERY then
              if #replies ~= 1 or replies[1].data ~= QUERY_REPLY then
                return "the query of a running program got "
                  .. vim.inspect(replies)
                  .. ", not one answer"
              end
            elseif rex[expected_id(i, msg)] ~= msg:match("state=([^:]*)") then
              return ("Rex shows %s for %s, not the report just forwarded"):format(
                vim.inspect(rex[expected_id(i, msg)]),
                expected_id(i, msg)
              )
            end
          end,
        })
      end
    end
    if RESTARTED[i] and s.exists and s.ended and not s.restarted and not s.opening then
      table.insert(evs, {
        describe = ("another program starts in buffer %d and TermOpen fires"):format(i),
        apply = function(nw)
          nw.b[i].running, nw.b[i].ended, nw.b[i].opening = true, false, true
          fire_term_open(i)
        end,
      })
    end
    if s.opening then
      table.insert(evs, {
        describe = ("the callback scheduled by buffer %d's TermOpen runs"):format(i),
        apply = function(nw)
          nw.b[i].opening, nw.b[i].restarted, nw.b[i].pending = false, true, {}
          for j in ipairs(RESTARTED[i]) do
            nw.b[i].pending[j] = true
          end
          if scheduled_on_open[i] then
            scheduled_on_open[i]()
          end
        end,
      })
    end
    if s.running and not s.opening then
      table.insert(evs, {
        describe = ("program %d exits and TermClose fires"):format(i),
        apply = function(nw)
          nw.b[i].running, nw.b[i].ended = false, true
          vim.api.nvim_exec_autocmds("TermClose", { buffer = b })
        end,
      })
    end
    if s.exists then
      table.insert(evs, {
        describe = s.running
            and ("buffer %d is wiped while its program runs: TermClose, then BufWipeout; undelivered requests are dropped"):format(
              i
            )
          or ("buffer %d is wiped: BufWipeout; undelivered requests are dropped"):format(i),
        apply = function(nw)
          local was_running = nw.b[i].running
          nw.b[i].running, nw.b[i].ended, nw.b[i].attached, nw.b[i].exists =
            false, true, false, false
          if was_running then
            vim.api.nvim_exec_autocmds("TermClose", { buffer = b })
          end
          in_wipeout = true
          vim.api.nvim_exec_autocmds("BufWipeout", { buffer = b })
          in_wipeout = false
        end,
      })
    end
  end
  table.insert(evs, {
    describe = "Neovim quits: VimLeavePre fires, then the UI stops",
    apply = function(nw)
      nw.quit = true
      vim.api.nvim_exec_autocmds("VimLeavePre", {})
      ui_alive = false
    end,
  })
  return evs
end

local function violated(w)
  for i, s in ipairs(w.b) do
    if s.ended or s.opening then
      local prefix = "nvim" .. bufs[i]
      for key in pairs(rex) do
        if key == prefix or vim.startswith(key, prefix .. "/") then
          return ("program %d has ended or been replaced but Rex still shows %s"):format(i, key)
        end
      end
    end
  end
  if w.quit and next(rex) then
    return "Neovim has quit but Rex still shows " .. table.concat(vim.tbl_keys(rex), ", ")
  end
end

local states, events_run = 0, 0

local function find_shortest_violation()
  local visited = {}
  local queue =
    { { w = initial_world(), rex = {}, plugin = plugin_state(), ui_alive = true, trail = {} } }
  local head = 1
  while queue[head] do
    local node = queue[head]
    head = head + 1
    local key = vim.inspect({ node.w, node.rex, node.plugin, node.ui_alive })
    if not visited[key] then
      visited[key] = true
      states = states + 1
      restore_plugin(node.plugin)
      rex, ui_alive = vim.deepcopy(node.rex), node.ui_alive
      for _, ev in ipairs(next_events(node.w)) do
        restore_plugin(node.plugin)
        rex, ui_alive = vim.deepcopy(node.rex), node.ui_alive
        local nw = vim.deepcopy(node.w)
        local trail = vim.list_extend(vim.deepcopy(node.trail), { ev.describe })
        events_run = events_run + 1
        local problem = ev.apply(nw) or violated(nw)
        if problem then
          return trail, problem
        end
        table.insert(queue, {
          w = nw,
          rex = vim.deepcopy(rex),
          plugin = plugin_state(),
          ui_alive = ui_alive,
          trail = trail,
        })
      end
    end
  end
end

local start = vim.uv.hrtime()
local bad, why = find_shortest_violation()
local secs = (vim.uv.hrtime() - start) / 1e9
if bad then
  local lines = {}
  for n, step in ipairs(bad) do
    lines[n] = ("  %d. %s"):format(n, step)
  end
  print(("VIOLATION: %s\n%s"):format(why, table.concat(lines, "\n")))
  os.exit(1)
end
print(
  ("ok: %d states, %d events, %.2fs; BufWipeout sent %d sequences; plugin state tracked in: %s"):format(
    states,
    events_run,
    secs,
    wipeout_sends,
    table.concat(
      vim.tbl_map(function(c)
        return c.name
      end, plugin_upvalues),
      ", "
    )
  )
)
os.exit(0)
