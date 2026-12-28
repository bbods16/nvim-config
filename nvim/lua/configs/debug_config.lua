-- Reads lua/debug_settings.lua and applies it. To change a setting, go there.
-- To make a brand-new button, look for the toy box (ACTIONS) below.
local M = {}

local PATH = vim.fn.stdpath "config" .. "/lua/debug_settings.lua"

-- used only for things left out of debug_settings.lua
local DEFAULTS = {
  layout = {},
  keys = {},
  panel_keys = {},
  bar = {},
  comments = { enabled = true, max_length = 90, current_color = "DiagnosticInfo", past_color = "Comment" },
  behavior = { close_when_finished = false, stop_at_main = true, input_height = 8, run_height = 12 },
  compile = { flags = { "-std=c++20" }, run = { "-O2" }, debug = { "-g", "-O0" } },
}

-- all the windows there are! left = your name for it, right = its real name
local WINDOWS = {
  variables = "scopes",
  breakpoints = "breakpoints",
  callstack = "stacks",
  watches = "watches",
  console = "repl",
  output = "console",
}
local SIDES = { "left", "right", "bottom", "top" }

-- ------------------------------------------------------------------- actions
local function cmd(c)
  return function()
    vim.cmd(c)
  end
end

local function change_value()
  local session = require("dap").session()
  if not session or not session.stopped_thread_id then
    return vim.notify("Pause the program first", vim.log.levels.WARN)
  end
  local name = vim.fn.expand "<cexpr>"
  if name == "" then
    return vim.notify("Put the cursor on a variable first", vim.log.levels.WARN)
  end
  vim.ui.input({ prompt = name .. " = " }, function(value)
    if not value or vim.trim(value) == "" then
      return
    end
    local frame = session.current_frame
    local expr = ("/nat %s = %s"):format(name, value)
    session:request("evaluate", { expression = expr, frameId = frame.id, context = "watch" }, function(err)
      vim.schedule(function()
        if err then
          return vim.notify("Couldn't set " .. name .. " to " .. value, vim.log.levels.ERROR)
        end
        session:_frame_set(frame) -- reload the windows and the comments
      end)
    end)
  end)
end

-- NEW FEATURES GO HERE! this is the toy box.
--   1. copy this toy into the list below and take the "--" off:
--        say_hi = { "Says hi", function() vim.notify "hi!!" end },
--   2. give it a button in debug_settings.lua, under keys:
--        say_hi = "<leader>dh",
--   3. close nvim, open it again, press the button. yay!
local ACTIONS = {
  run = { "Compile and run C++", function() require("configs.cpp_run").run() end },
  start = { "Compile and debug, or continue", function() require("configs.cpp_run").debug() end },
  breakpoint = { "Add breakpoint at line", cmd "DapToggleBreakpoint" },
  new_input = { "Debugger: change input and restart", function() require("configs.cpp_run").edit_input() end },
  next_line = { "Debugger: next line", cmd "DapStepOver" },
  step_into = { "Debugger: step into function", cmd "DapStepInto" },
  quit = {
    "Debugger: stop and close panels",
    function()
      require("dap").terminate()
      require("dapui").close()
      require("configs.dap_keys").hide()
    end,
  },
  set_value = { "Debugger: change variable", change_value },
  inspect = { "Debugger: show value", function() require("dapui").eval() end },
  step_out = { "Debugger: step out", function() require("dap").step_out() end },
  run_to_cursor = { "Debugger: run to cursor", function() require("dap").run_to_cursor() end },
  conditional_breakpoint = {
    "Debugger: conditional breakpoint",
    function()
      vim.ui.input({ prompt = "Stop here only when: " }, function(c)
        if c and vim.trim(c) ~= "" then
          require("dap").set_breakpoint(c)
        end
      end)
    end,
  },
  clear_breakpoints = { "Debugger: remove all breakpoints", function() require("dap").clear_breakpoints() end },
  toggle_panels = { "Debugger: hide/show panels", function() require("dapui").toggle() end },
}

-- ------------------------------------------------------------- load and check
local function names(t)
  local out = vim.tbl_keys(t)
  table.sort(out)
  return table.concat(out, ", ")
end

-- returns the problems in a settings table, in plain words
local function check(s)
  local bad = {}
  for side, list in pairs(s.layout) do
    if not vim.tbl_contains(SIDES, side) then
      bad[#bad + 1] = ('layout: "%s" is not a side (left, right, bottom, top)'):format(side)
    elseif type(list) ~= "table" then
      bad[#bad + 1] = ("layout: %s must look like { size = 40, \"variables\" }"):format(side)
    else
      for _, w in ipairs(list) do
        local name = type(w) == "table" and w[1] or w
        if not WINDOWS[name] then
          bad[#bad + 1] = ('layout: no window called "%s". Use: %s'):format(tostring(name), names(WINDOWS))
        end
      end
    end
  end
  for action in pairs(s.keys) do
    if not ACTIONS[action] then
      bad[#bad + 1] = ('keys: no action called "%s". Use: %s'):format(tostring(action), names(ACTIONS))
    end
  end
  for state, list in pairs(s.bar) do
    for _, item in ipairs(list) do
      if not ACTIONS[item[1]] then
        bad[#bad + 1] = ('bar.%s: no action called "%s"'):format(state, tostring(item[1]))
      end
    end
  end
  return bad
end

local current

-- read the file; on any mistake, say what's wrong and return nil
local function read()
  local chunk, err = loadfile(PATH)
  local ok, s
  if chunk then
    ok, s = pcall(chunk)
    err = not ok and s or nil
  end
  if err or type(s) ~= "table" then
    vim.notify("debug_settings.lua has a mistake:\n" .. tostring(err or "it must return { ... }"), vim.log.levels.ERROR)
    return nil
  end
  local out = {}
  for section, default in pairs(DEFAULTS) do
    local given = s[section]
    if type(given) ~= "table" then
      out[section] = default
    elseif section == "layout" or section == "keys" or section == "bar" or section == "panel_keys" then
      out[section] = given -- as written, so deleting a line really removes it
    else
      out[section] = {}
      for k, v in pairs(default) do
        out[section][k] = v
        if given[k] ~= nil then
          out[section][k] = given[k]
        end
      end
    end
  end
  local bad = check(out)
  if #bad > 0 then
    vim.notify("debug_settings.lua:\n" .. table.concat(bad, "\n"), vim.log.levels.ERROR)
    return nil
  end
  return out
end

function M.get()
  if not current then
    current = read() or vim.deepcopy(DEFAULTS)
  end
  return current
end

-- --------------------------------------------------------------------- windows
function M.dapui_config()
  local s = M.get()
  local layouts = {}
  for _, side in ipairs(SIDES) do
    local list = s.layout[side]
    if list and #list > 0 then
      local free, unsized = 1, 0
      for _, w in ipairs(list) do
        if type(w) == "table" and w[2] then
          free = free - w[2]
        else
          unsized = unsized + 1
        end
      end
      local elements = {}
      for _, w in ipairs(list) do
        local name = type(w) == "table" and w[1] or w
        local share = type(w) == "table" and w[2] or math.max(free, 0.1) / unsized
        elements[#elements + 1] = { id = WINDOWS[name], size = share }
      end
      local vertical = side == "left" or side == "right"
      layouts[#layouts + 1] = { position = side, size = list.size or (vertical and 40 or 10), elements = elements }
    end
  end
  return { layouts = layouts, mappings = s.panel_keys }
end

-- swap the layout without touching the program that's being debugged
local function relayout()
  if not package.loaded["dapui"] then
    return -- not started yet: it will read the new settings when it is
  end
  local dapui, windows = require "dapui", require "dapui.windows"
  local open = false
  for _, l in ipairs(windows.layouts) do
    open = open or l:is_open()
  end
  dapui.close()
  require("dapui.config").setup(M.dapui_config())
  local buffers = {}
  for _, id in pairs(WINDOWS) do
    buffers[id] = dapui.elements[id].buffer
  end
  windows.setup(buffers)
  if open then
    dapui.open()
  end
end

-- ------------------------------------------------------------------------ keys
local mapped = {}

function M.keys_for(action)
  local k = M.get().keys[action]
  return type(k) == "string" and { k } or type(k) == "table" and k or {}
end

function M.map_keys()
  for _, lhs in ipairs(mapped) do
    pcall(vim.keymap.del, "n", lhs)
  end
  mapped = {}
  for action in pairs(M.get().keys) do
    for _, lhs in ipairs(M.keys_for(action)) do
      vim.keymap.set("n", lhs, ACTIONS[action][2], { desc = ACTIONS[action][1] })
      mapped[#mapped + 1] = lhs
    end
  end
end

-- ----------------------------------------------------------------------- setup
function M.reload()
  local new = read()
  if not new then
    return -- keep using the last good settings
  end
  current = new
  M.map_keys()
  relayout()
  if package.loaded["configs.dap_inline"] then
    require("configs.dap_inline").refresh()
  end
  vim.defer_fn(function()
    require("configs.dap_keys").restore()
  end, 150)
  vim.notify "Debugger settings applied"
end

function M.setup()
  M.map_keys()
  vim.api.nvim_create_user_command("DebugSettings", function()
    vim.cmd.edit(vim.fn.fnameescape(PATH))
  end, { desc = "Edit the debugger settings" })
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = vim.api.nvim_create_augroup("DebugSettings", { clear = true }),
    pattern = PATH,
    callback = vim.schedule_wrap(M.reload),
  })
end

return M
