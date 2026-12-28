-- While debugging, the bottom bar lists the keys you can press right now.
-- What it shows is set in lua/debug_settings.lua, under `bar`.
local M = {}

local visible = false
local normal_order

-- looked up each time: NvChad swaps this table out when a config file is saved
local function statusline()
  return require("nvconfig").ui.statusline
end

local function hint(key, text)
  return "%#St_NormalMode# " .. key .. " %#St_LspMsg# " .. text .. "  "
end

local function bar()
  local config = require "configs.debug_config"
  local session = require("dap").session()
  local state = not session and "finished" or session.stopped_thread_id and "paused" or "running"
  local changed = state == "paused" and require("configs.cpp_run").changed()

  local shown, all_leader = {}, true
  for _, item in ipairs(config.get().bar[state] or {}) do
    local key = config.keys_for(item[1])[1]
    if key and vim.o.columns >= (item.min_columns or 0) then
      all_leader = all_leader and key:lower():match "^<leader>" ~= nil
      shown[#shown + 1] = { key, changed and item.when_changed or item[2] }
    end
  end
  -- all keys start with Space: say it once in front. Otherwise say it per key.
  local hints = {}
  for _, h in ipairs(shown) do
    local key = h[1]:gsub("^<[lL]eader>", all_leader and "" or "Space "):gsub("^<(.+)>$", "%1"):gsub("%%", "%%%%")
    hints[#hints + 1] = hint(key, h[2])
  end
  local lead = state == "finished" and "Finished   " or state == "running" and "Running...   " or ""
  return "%#St_LspMsg#" .. lead .. (all_leader and #hints > 0 and "Space +  " or "") .. table.concat(hints)
end

function M.show()
  local stl = statusline()
  if not (stl.modules and stl.modules.dapkeys and visible) then
    normal_order = stl.order
  end
  visible = true
  stl.modules = vim.tbl_extend("force", stl.modules or {}, { dapkeys = bar })
  stl.order = { "mode", "%=", "dapkeys", "%=" }
  vim.cmd "redrawstatus"
end

function M.hide()
  if visible then
    statusline().order = normal_order
  end
  visible = false
  vim.cmd "redrawstatus"
end

-- put the hints back after NvChad has reloaded its bar
function M.restore()
  if visible then
    M.show()
  end
end

return M
