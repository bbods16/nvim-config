-- F5: compile + run.   <leader>dr: compile with debug info + debug.
local M = {}

-- flags, window heights and so on come from lua/debug_settings.lua
local function settings(section)
  return require("configs.debug_config").get()[section]
end

-- full g++ command for the current file
local function gpp(src, exe, extra)
  local cmd = { "g++" }
  vim.list_extend(cmd, settings("compile").flags)
  vim.list_extend(cmd, extra)
  vim.list_extend(cmd, { src, "-o", exe })
  return cmd
end

local OUT = vim.fn.stdpath "cache" .. "/cpp-debug"
local typed = {} -- [source file] = true once you've given it input with <leader>da
local last -- the most recent debug build: { buf, src, tick, input, stamp }

local function cache_name(src)
  vim.fn.mkdir(OUT, "p")
  return OUT .. "/" .. vim.fn.fnamemodify(src, ":t:r") .. "-" .. vim.fn.sha256(src):sub(1, 8)
end

-- where this file's input lives: input.txt next to it, else a private file
local function input_path(src)
  local own = vim.fn.fnamemodify(src, ":h") .. "/input.txt"
  if vim.fn.filereadable(own) == 1 then
    return own, true
  end
  return cache_name(src) .. ".in", typed[src] or false
end

local function stamp(path)
  local st = path and vim.uv.fs_stat(path)
  return st and (st.mtime.sec .. "." .. st.mtime.nsec .. "." .. st.size) or ""
end

-- save the file; return its path, its folder, and its input file if it has one
local function prepare(buf)
  vim.api.nvim_buf_call(buf, function()
    vim.cmd "update"
  end)
  local src = vim.api.nvim_buf_get_name(buf)
  local input, use = input_path(src)
  return src, vim.fn.fnamemodify(src, ":h"), use and input or nil
end

local run_win, code_win

function M.run()
  -- pressed inside the output window: go back to the code first
  if vim.api.nvim_get_current_win() == run_win and code_win and vim.api.nvim_win_is_valid(code_win) then
    vim.api.nvim_set_current_win(code_win)
  end
  if vim.bo.filetype ~= "cpp" then
    return vim.notify("F5 only works in a C++ file", vim.log.levels.WARN)
  end
  local src, dir, input = prepare(vim.api.nvim_get_current_buf())
  local exe = vim.fn.fnamemodify(src, ":r")

  local parts = vim.tbl_map(vim.fn.shellescape, gpp(src, exe, settings("compile").run))
  local cmd = table.concat(parts, " ") .. " && " .. vim.fn.shellescape(exe)
  if input then
    cmd = cmd .. " < " .. vim.fn.shellescape(input)
  end

  -- replace the previous output window instead of stacking new ones
  if run_win and vim.api.nvim_win_is_valid(run_win) then
    vim.api.nvim_win_close(run_win, true)
  end
  vim.cmd "cclose"
  code_win = vim.api.nvim_get_current_win()
  vim.cmd("botright " .. settings("behavior").run_height .. "new")
  run_win = vim.api.nvim_get_current_win()
  vim.fn.jobstart({ "sh", "-c", cmd }, { term = true, cwd = dir })
  vim.bo.buflisted = false -- no tab for it
  vim.bo.bufhidden = "wipe" -- gone once closed
end

-- has the code or its input changed since the running debug build was made?
function M.changed()
  if not last or not vim.api.nvim_buf_is_loaded(last.buf) then
    return false
  end
  local input, use = input_path(last.src)
  input = use and input or nil
  return vim.api.nvim_buf_get_changedtick(last.buf) ~= last.tick or input ~= last.input or stamp(input) ~= last.stamp
end

-- compile, then (re)start the debugger on the new build
local function build_and_debug(buf)
  local dap = require "dap"
  local src, dir, input = prepare(buf)
  local exe = cache_name(src)
  local build = {
    buf = buf,
    src = src,
    tick = vim.api.nvim_buf_get_changedtick(buf),
    input = input,
    stamp = stamp(input),
  }

  local function launch()
    last = build
    local config = {
      name = "Debug " .. vim.fn.fnamemodify(src, ":t"),
      type = "codelldb",
      request = "launch",
      program = exe,
      cwd = dir,
      stdio = input and { input } or nil,
    }
    -- no breakpoint in this file: pause at main() so it can't run straight past you
    if settings("behavior").stop_at_main and vim.tbl_isempty(require("dap.breakpoints").get(buf)[buf] or {}) then
      config.preRunCommands = { "breakpoint set --one-shot true --name main" }
      vim.notify "No breakpoint set, so stopping at main()"
    end
    dap.run(config)
  end

  vim.notify "Compiling for debug..."
  vim.system(gpp(src, exe .. ".new", settings("compile").debug), { text = true, cwd = dir }, function(res)
    vim.schedule(function()
      if res.code ~= 0 then
        vim.fn.setqflist({}, "r", { title = "g++", lines = vim.split(res.stderr, "\n") })
        vim.cmd "botright copen"
        return vim.notify("Compile failed: errors are in the list below", vim.log.levels.ERROR)
      end
      vim.cmd "cclose"
      local function swap_and_launch()
        os.rename(exe .. ".new", exe)
        launch()
      end
      if dap.session() then
        dap.terminate { on_done = vim.schedule_wrap(swap_and_launch) }
      else
        swap_and_launch()
      end
    end)
  end)
end

-- the C++ file to debug: this one, or the last one if you're in a debugger panel
local function target()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].buftype == "" and vim.bo[buf].filetype == "cpp" then
    return buf
  end
  return last and vim.api.nvim_buf_is_loaded(last.buf) and last.buf or nil
end

-- <leader>dr: start, continue, or rebuild if something changed
function M.debug()
  local dap = require "dap"
  local session = dap.session()
  if session then
    if M.changed() then
      return build_and_debug(last.buf)
    elseif session.stopped_thread_id then
      return dap.continue()
    end
    -- still running: most likely waiting for cin, so jump to where you type it
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "dapui_console" then
        vim.api.nvim_set_current_win(win)
        vim.cmd "startinsert"
        return vim.notify "Program is running. If it's waiting for input, type it here"
      end
    end
    -- the output window was removed from the layout: pop it up instead
    require("dapui").float_element("console", { enter = true })
    return vim.notify "Program is running. If it's waiting for input, type it here"
  end
  local buf = target()
  if not buf then
    return dap.continue()
  end
  build_and_debug(buf)
end

-- <leader>da: edit the program's input in a small window, then restart with it
function M.edit_input()
  local buf = require("dap").session() and last and last.buf or target()
  if not buf then
    return vim.notify("Open a C++ file first", vim.log.levels.WARN)
  end
  local src = vim.api.nvim_buf_get_name(buf)
  local path = input_path(src)
  local lines = vim.fn.filereadable(path) == 1 and vim.fn.readfile(path) or {}

  local back = vim.api.nvim_get_current_win()
  vim.cmd("botright " .. settings("behavior").input_height .. "new")
  local win, ibuf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
  vim.bo[ibuf].buftype = "nofile"
  vim.bo[ibuf].bufhidden = "wipe"
  vim.bo[ibuf].buflisted = false
  vim.b[ibuf].completion = false
  vim.wo[win].winfixheight = true
  vim.wo[win].winbar = " Input for " .. vim.fn.fnamemodify(src, ":t") .. "   |   Esc then Enter = run with it   |   q = cancel"
  vim.api.nvim_buf_set_lines(ibuf, 0, -1, false, lines)

  local function close()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
    if vim.api.nvim_win_is_valid(back) then
      vim.api.nvim_set_current_win(back)
    end
  end
  vim.keymap.set("n", "q", close, { buffer = ibuf })
  vim.keymap.set("n", "<CR>", function()
    local new = vim.api.nvim_buf_get_lines(ibuf, 0, -1, false)
    local empty = vim.trim(table.concat(new, "")) == ""
    vim.fn.writefile(empty and {} or new, path)
    typed[src] = not empty
    close()
    build_and_debug(buf)
  end, { buffer = ibuf })
  vim.cmd(#lines == 0 and "startinsert" or "normal! G$")
end

return M
