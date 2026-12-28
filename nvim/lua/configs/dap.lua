local dap = require "dap"
local dapui = require "dapui"
local settings = require "configs.debug_config" -- reads lua/debug_settings.lua

dapui.setup(settings.dapui_config())

-- Open the panels when a session starts. They stay open when the program ends,
-- so you can read its output, unless behavior.close_when_finished is on.
dap.listeners.after.event_initialized["dapui_config"] = function()
  dapui.open()
  require("configs.dap_keys").show()
end
dap.listeners.after.event_terminated["dapui_config"] = vim.schedule_wrap(function()
  if settings.get().behavior.close_when_finished then
    dapui.close()
    require("configs.dap_keys").hide()
  end
end)

-- Keep the program's output in view: scroll the output panel to its last
-- non-empty line whenever the program pauses or ends.
local function show_output()
  -- you were typing input in that panel: go back to the code so keys work again
  if vim.api.nvim_get_mode().mode == "t" and vim.bo.filetype == "dapui_console" then
    vim.cmd "stopinsert"
    vim.schedule(function()
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        local buf = vim.api.nvim_win_get_buf(win)
        if vim.bo[buf].filetype == "cpp" and vim.bo[buf].buftype == "" then
          return vim.api.nvim_set_current_win(win)
        end
      end
    end)
  end
  vim.defer_fn(function()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].filetype == "dapui_console" then
        local last = vim.api.nvim_buf_line_count(buf)
        while last > 1 and vim.api.nvim_buf_get_lines(buf, last - 1, last, false)[1]:match "^%s*$" do
          last = last - 1
        end
        vim.api.nvim_win_call(win, function()
          vim.api.nvim_win_set_cursor(win, { last, 0 })
          vim.fn.winrestview { topline = math.max(1, last - vim.api.nvim_win_get_height(win) + 1) }
        end)
      end
    end
  end, 200)
end
dap.listeners.after.event_stopped["show_output"] = vim.schedule_wrap(show_output)
dap.listeners.after.event_terminated["show_output"] = vim.schedule_wrap(show_output)
dap.listeners.after.event_exited["show_output"] = vim.schedule_wrap(show_output)

-- refresh the key hints in the bottom bar when the program pauses, resumes or ends
for _, event in ipairs { "event_stopped", "event_continued", "continue", "next", "stepIn", "event_terminated", "event_exited" } do
  dap.listeners.after[event]["dap_keys"] = function()
    vim.defer_fn(function() vim.cmd "redrawstatus" end, 100)
  end
end

-- values next to each line while paused:  if (x < 0)  // 1 < 0 => false
require("configs.dap_inline").setup()
