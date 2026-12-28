-- ============================================================================
--  DEBUGGER SETTINGS            open from anywhere with  :DebugSettings
--  Save this file and the changes apply right away, even while debugging.
-- ============================================================================
return {

  -- WINDOWS ------------------------------------------------------------------
  -- Delete a name to remove that window. Add a name to add it. Reorder freely.
  --   names:  "variables" "breakpoints" "callstack" "watches" "console" "output"
  --   sides:  left  right  bottom  top      (delete a whole side to hide it)
  --   size:   columns for left/right, rows for bottom/top
  -- Windows share a side equally. For a bigger one: { "variables", 0.6 }
  layout = {
    -- windows live here! add a name = new window. poof!
    -- want one on the right? take the "--" off this guy:
    -- right = { size = 40, "watches" },
    left = { size = 40, "variables", "breakpoints", "callstack", "watches" },
    bottom = { size = 10, "console", "output" },
  },

  -- KEYS ---------------------------------------------------------------------
  -- false = no key.  Two keys for one action: { "<leader>do", "<F10>" }
  keys = {
    -- buttons go here! pick a thing, give it a button. boop!
    run = "<F5>", -- compile and run without the debugger
    start = "<leader>dr", -- start / continue / rebuild
    breakpoint = "<leader>db",
    new_input = "<leader>da",
    next_line = "<leader>do",
    step_into = "<leader>di",
    quit = "<leader>dq",

    -- extras, off until you give them a key
    -- these guys are sleeping. swap false for a button to wake them up!
    --   like this:  set_value = "<leader>dv",
    set_value = false, -- change the variable under the cursor
    inspect = false, -- pop up the value under the cursor
    step_out = false, -- finish this function
    run_to_cursor = false,
    conditional_breakpoint = false, -- only stop when e.g.  i == 5
    clear_breakpoints = false,
    toggle_panels = false, -- hide / show all the windows
  },

  -- keys that work inside the debugger windows
  panel_keys = {
    -- buttons for INSIDE the little windows. change the letters if you want!
    edit = "e", -- on a variable: type a new value for it
    expand = { "<CR>", "<2-LeftMouse>" }, -- open up a vector, struct, ...
    remove = "d", -- delete a watch
    watch = "w", -- on a variable: add it to watches
    open = "o", -- jump to that line of code
    toggle = "t", -- turn a breakpoint on/off
    repl = "r", -- send to the console
  },

  -- BOTTOM BAR ---------------------------------------------------------------
  -- { action from `keys` above, label }.  Actions without a key are skipped.
  bar = {
    -- the button helper at the bottom! new button up there? tell it here too:
    --   { "set_value", "change it!" },
    paused = {
      { "next_line", "next line" },
      { "step_into", "step into" },
      { "start", "continue", when_changed = "REBUILD" },
      { "breakpoint", "breakpoint", min_columns = 110 }, -- hidden if narrower
      { "new_input", "new input" },
      { "quit", "quit" },
    },
    running = {
      { "start", "type input" },
      { "new_input", "new input" },
      { "quit", "stop" },
    },
    finished = {
      { "start", "run again" },
      { "new_input", "new input" },
      { "quit", "close" },
    },
  },

  -- COMMENTS NEXT TO THE CODE     // 1 < 0 => false --------------------------
  comments = {
    -- the magic notes next to your code. too noisy? enabled = false. shhh!
    -- pretty colors to try: "DiagnosticOk" "DiagnosticWarn" "DiagnosticError" "String"
    enabled = true,
    max_length = 90,
    current_color = "DiagnosticInfo", -- the line about to run
    past_color = "Comment", -- the other lines
  },

  -- BEHAVIOR -----------------------------------------------------------------
  behavior = {
    -- yes/no switches and how tall stuff is. flip them, nothing explodes!
    close_when_finished = false, -- true: close the windows when the program ends
    stop_at_main = true, -- pause at main() if there's no breakpoint
    input_height = 8, -- rows of the "new input" window
    run_height = 12, -- rows of the F5 output window
  },

  -- COMPILER -----------------------------------------------------------------
  compile = {
    -- secret codes for the compiler robot. add more inside the { }
    --   bug catcher: put "-fsanitize=address" in run
    flags = { "-std=c++20", "-DLOCAL", "-Wall", "-Wextra" }, -- always used
    run = { "-O2" }, -- added for F5
    debug = { "-g", "-O0" }, -- added for the debugger (keep -g!)
  },
}
