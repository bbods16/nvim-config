-- While the debugger is paused, show what each line evaluates to as a comment:
--     if (x < 0) {        // 1 < 0 => false
--     total += n;         // total = 3 + 4 => 7
--
-- * the line about to run (bright) shows what it is going to do
-- * lines that already ran (grey) are redone with the values as they are now
--
-- It only reads variables. It never runs your assignments, ++ or functions
-- (except size/length/empty), so it can't change what your program does.
local M = {}

local ns = vim.api.nvim_create_namespace "dap_inline"
local MAX_REQUESTS = 250
local generation = 0
local wrapped = {} -- [stack depth] = { row = last row, loops = { [loop start row] = true } }

local function clear_marks()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    end
  end
end

function M.clear()
  generation = generation + 1
  wrapped = {}
  clear_marks()
end

-- ---------------------------------------------------------------- tree helpers
local LOOPS = { for_statement = true, for_range_loop = true, while_statement = true, do_statement = true }
local BLOCKS = { compound_statement = true, case_statement = true, translation_unit = true }
local FN = { function_definition = true, lambda_expression = true }
local STREAMS = { cin = true, cout = true, cerr = true, endl = true, std = true }

local function field(n, name)
  return n:field(name)[1]
end

local function contains(outer, row, col)
  local r1, c1, r2, c2 = outer:range()
  return (row > r1 or (row == r1 and col >= c1)) and (row < r2 or (row == r2 and col < c2))
end

local function starts_before(a, b)
  local r1, c1 = a:start()
  local r2, c2 = b:start()
  return r1 < r2 or (r1 == r2 and c1 <= c2)
end

local function find_up(n, types)
  while n and not types[n:type()] do
    n = n:parent()
  end
  return n
end

-- One pass over the function for one pause. Runs inside a coroutine.
local function new_pass(session, frame, buf, cur, cur_row)
  local P = { requests = 0, cache = {}, override = {} }

  local function text(n)
    return (vim.treesitter.get_node_text(n, buf):gsub("%s+", " "))
  end

  -- ask the debugger for a value; nil if it can't tell us
  local function ask(expr)
    if P.cache[expr] ~= nil then
      return P.cache[expr] or nil
    end
    P.requests = P.requests + 1
    if P.requests > MAX_REQUESTS then
      return nil
    end
    local co = coroutine.running()
    session:request("evaluate", { expression = expr, frameId = frame.id, context = "watch" }, function(err, resp)
      vim.schedule(function()
        local ok, e = coroutine.resume(co, not err and resp or false)
        if not ok then
          vim.notify("inline values: " .. tostring(e), vim.log.levels.WARN)
        end
      end)
    end)
    local resp = coroutine.yield()
    P.cache[expr] = resp
    return resp or nil
  end

  -- names a declarator introduces: { name = identifier node }
  local function names_of(d, out)
    local t = d:type()
    if t == "identifier" then
      out[text(d)] = d
    elseif t == "structured_binding_declarator" then
      for c in d:iter_children() do
        if c:type() == "identifier" then
          out[text(c)] = c
        end
      end
    else
      local inner = field(d, "declarator")
      if not inner and (t == "reference_declarator" or t == "pointer_declarator") then
        inner = d:named_child(d:named_child_count() - 1)
      end
      if inner then
        names_of(inner, out)
      end
    end
    return out
  end

  local function declared(decl, name)
    if decl and decl:type() == "declaration" then
      for _, d in ipairs(decl:field "declarator") do
        local hit = names_of(d, {})[name]
        if hit then
          return hit
        end
      end
    end
  end

  -- which declaration does `name` mean when used at node `at`?
  local function resolve(name, at)
    local n = at
    while n do
      local t = n:type()
      if BLOCKS[t] then
        local found
        for c in n:iter_children() do
          if c:named() and starts_before(c, at) then
            found = declared(c, name) or found
          end
        end
        if found then
          return found, t == "translation_unit" and "global" or "block"
        end
      elseif t == "for_statement" then
        local hit = declared(field(n, "initializer"), name)
        if hit then
          return hit, "for"
        end
      elseif t == "for_range_loop" then
        local d, body = field(n, "declarator"), field(n, "body")
        local r, c = at:start()
        if d and body and contains(body, r, c) then
          local hit = names_of(d, {})[name]
          if hit then
            return hit, "range"
          end
        end
      elseif FN[t] then
        local fd = field(n, "declarator")
        while fd and not field(fd, "parameters") do
          fd = field(fd, "declarator")
        end
        local params = fd and field(fd, "parameters")
        if params then
          for c in params:iter_children() do
            local d = c:named() and field(c, "declarator")
            local hit = d and names_of(d, {})[name]
            if hit then
              return hit, "param"
            end
          end
        end
      end
      n = n:parent()
    end
  end

  -- true if `name` at `node` is the same, already initialised, variable we
  -- would read at the paused line (so two loops both using `i` don't mix)
  local function visible(name, node)
    if P.override[name] then
      return true
    end
    local a = resolve(name, node)
    local b, kind = resolve(name, cur)
    if not a and not b then
      return true
    end
    if not a or not b or a:id() ~= b:id() then
      return false
    end
    if kind == "block" then
      local row = a:start()
      return row < cur_row
    end
    return true
  end

  -- turn a debugger answer into: text to show, C++ literal to compute with
  local function scalar(resp, expr)
    local v = resp.result
    local ty = (resp.type or ""):gsub("const ", ""):gsub("%s*&+$", "")
    if ty:match "%*%s*$" then
      local addr = ask("/nat (unsigned long long)(" .. expr .. ")")
      if not addr or not addr.result:match "^%d+$" then
        return nil
      end
      if addr.result == "0" then
        return "nullptr", ("((%s)0)"):format(ty)
      end
      return ("0x%x"):format(tonumber(addr.result)), ("((%s)%sull)"):format(ty, addr.result)
    end
    if ty:match "size_type$" then
      ty = "unsigned long"
    elseif ty:match "[<%[]" then
      if not ty:match "::value_type$" then
        return nil
      end
      ty = nil
    end
    if v:match "^%-?%d+$" then
      local big = #v > 9 and (v:sub(1, 1) == "-" and "ll" or "ull") or ""
      return v, ("((%s)%s%s)"):format(ty or "long long", v, big)
    elseif v:match "^%-?%d+%.?%d*[eE]?[%+%-]?%d*$" then
      return v, ("((%s)%s)"):format(ty or "double", v)
    elseif v == "true" or v == "false" or v:match "^'\\?.'$" then
      return v, ("((%s)%s)"):format(ty or (v:sub(1, 1) == "'" and "char" or "bool"), v)
    end
  end

  -- compute with literals only: nothing in the program is touched
  local function compute(lit)
    local r = lit and ask("/nat " .. lit)
    if r then
      return scalar(r, lit)
    end
  end

  -- can this be read without running anything?  x   a.b   p->next
  local function plain(n)
    local t = n:type()
    if t == "identifier" then
      return not P.override[text(n)] and visible(text(n), n)
    elseif t == "this" then
      return true
    elseif t == "field_expression" then
      return plain(field(n, "argument"))
    elseif t == "parenthesized_expression" then
      return plain(n:named_child(0))
    end
    return false
  end

  local ev

  -- debugger expression for a[i][j], with each index already worked out.
  -- For one character of a string it returns { char } instead.
  local function indexed(n)
    if n:type() ~= "subscript_expression" then
      return plain(n) and text(n) or nil
    end
    local base = indexed(field(n, "argument"))
    local list = field(n, "indices")
    if type(base) ~= "string" or not list or list:named_child_count() ~= 1 then
      return nil
    end
    local _, lit = ev(list:named_child(0))
    local idx = compute(lit)
    local b = idx and idx:match "^%d+$" and ask(base)
    if not b then
      return nil
    end
    local ty = (b.type or ""):gsub("^const ", ""):gsub("%s*&+$", "")
    -- maps are left out on purpose: the debugger would read [k] as "k-th item"
    if ty:match "^std::vector" or ty:match "^std::array" or ty:match "^std::deque" or ty:match "%]$" then
      return ("%s[%s]"):format(base, idx)
    elseif ty:match "string" and b.result:match '^"[^\\]*"$' then
      local at = tonumber(idx) + 1
      local ch = b.result:sub(2, -2):sub(at, at)
      return ch ~= "" and { ch } or nil
    end
  end

  -- returns: text with values filled in, C++ literal, was a variable involved
  function ev(n)
    if not n then
      return nil
    end
    local t = n:type()
    if t == "number_literal" or t == "char_literal" or t == "true" or t == "false" then
      return text(n), text(n), false
    elseif t == "null" or t == "nullptr" then
      return text(n), "nullptr", false
    elseif t == "identifier" then
      local name = text(n)
      local o = P.override[name]
      if o then
        return o[1], o[2], true
      end
      if STREAMS[name] or not visible(name, n) then
        return nil
      end
      local r = ask(name)
      if r then
        local v, lit = scalar(r, name)
        return v, lit, true
      end
    elseif t == "field_expression" then
      local r = plain(n) and ask("/nat " .. text(n))
      if r then
        local v, lit = scalar(r, text(n))
        return v, lit, true
      end
    elseif t == "pointer_expression" then
      local r = text(n):sub(1, 1) == "*" and plain(field(n, "argument")) and ask("/nat " .. text(n))
      if r then
        local v, lit = scalar(r, text(n))
        return v, lit, true
      end
    elseif t == "subscript_expression" then
      local e = indexed(n)
      if type(e) == "table" then
        local q = "'" .. e[1] .. "'"
        return q, e[1] ~= "'" and "((char)" .. q .. ")" or nil, true
      end
      local r = e and ask(e)
      if r then
        local v, lit = scalar(r, e)
        return v, lit, true
      end
    elseif t == "parenthesized_expression" then
      local v, lit, dyn = ev(n:named_child(0))
      if v then
        return "(" .. v .. ")", lit and "(" .. lit .. ")", dyn
      end
    elseif t == "unary_expression" then
      local op = text(field(n, "operator"))
      local v, lit, dyn = ev(field(n, "argument"))
      if v then
        return op .. v, lit and op .. " " .. lit, dyn
      end
    elseif t == "cast_expression" then
      local ty = text(field(n, "type"))
      local v, lit, dyn = ev(field(n, "value"))
      if v then
        return ("(%s)%s"):format(ty, v), lit and ("((%s)%s)"):format(ty, lit), dyn
      end
    elseif t == "binary_expression" then
      local op = text(field(n, "operator"))
      local lv, ll, ld = ev(field(n, "left"))
      if not lv or not ll then
        return nil
      end
      if op == "&&" or op == "||" or op == "and" or op == "or" then
        -- like C++: skip the right side when the left side already decides it
        local stop = (op == "&&" or op == "and") and "false" or "true"
        if compute("(bool)(" .. ll .. ")") == stop then
          return lv .. " " .. op .. " ...", stop, ld
        end
      end
      local rv, rl, rd = ev(field(n, "right"))
      if rv and rl then
        return lv .. " " .. op .. " " .. rv, ("(%s %s %s)"):format(ll, op, rl), ld or rd
      end
    elseif t == "call_expression" then
      local f, args = field(n, "function"), field(n, "arguments")
      local fname = text(f):gsub("^std::", "")
      if f:type() == "field_expression" and args:named_child_count() == 0 then
        local method, obj = text(field(f, "field")), field(f, "argument")
        if (method == "size" or method == "length" or method == "empty") and plain(obj) then
          local o = ask(text(obj))
          local size = o and o.result:match "^size=(%d+)$"
          if size and method ~= "empty" then
            return size, "((unsigned long)" .. size .. ")", true
          elseif size then
            local e = tostring(size == "0")
            return e, e, true
          end
          local r = ask("/nat " .. text(n))
          if r then
            local v, lit = scalar(r, text(n))
            return v, lit, true
          end
        end
      elseif (fname == "max" or fname == "min") and args:named_child_count() == 2 then
        local av, al, ad = ev(args:named_child(0))
        local bv, bl, bd = ev(args:named_child(1))
        if al and bl then
          local op = fname == "max" and ">=" or "<="
          return ("%s(%s, %s)"):format(fname, av, bv), ("(%s %s %s ? %s : %s)"):format(al, op, bl, al, bl), ad or bd
        end
      elseif fname == "abs" and args:named_child_count() == 1 then
        local v, l, d = ev(args:named_child(0))
        if l then
          return ("abs(%s)"):format(v), ("(%s < 0 ? -%s : %s)"):format(l, l, l), d
        end
      end
    end
    return nil
  end

  -- value of a whole variable, containers included:  a = {3, -5, 4, ...}
  local function show_value(n)
    local v = ev(n)
    if v then
      return v
    end
    local e = indexed(n)
    local r = type(e) == "string" and ask(e)
    if not r then
      return nil
    end
    local size = tonumber(r.result:match "^size=(%d+)$" or "")
    local ty = r.type or ""
    if size and (ty:match "^std::vector" or ty:match "^std::deque") then
      local items = {}
      for i = 0, math.min(size, 8) - 1 do
        local item = ask(("%s[%d]"):format(e, i))
        if not item then
          return r.result
        end
        items[#items + 1] = item.result
      end
      return "{" .. table.concat(items, ", ") .. (size > 8 and ", ..." or "") .. "}"
    end
    return r.result
  end

  -- fallback: just list the variables used
  local function used(n)
    local out, seen = {}, {}
    local function walk(x)
      local t = x:type()
      if FN[t] or #out >= 3 then
        return
      end
      if t == "identifier" then
        local name = text(x)
        if not seen[name] and not STREAMS[name] then
          seen[name] = true
          local parent = x:parent()
          local callee = parent:type() == "call_expression" and field(parent, "function")
          local called = callee and callee:id() == x:id()
          if not called and (resolve(name, x) or P.override[name]) and visible(name, x) then
            local v = show_value(x)
            if v then
              out[#out + 1] = name .. " = " .. v
            end
          end
        end
      end
      for c in x:iter_children() do
        if c:named() then
          walk(c)
        end
      end
    end
    walk(n)
    return #out > 0 and table.concat(out, ", ") or nil
  end

  local function with_result(v, lit, dyn)
    if not v or not dyn then
      return nil
    end
    local res = compute(lit)
    if res and res ~= v then
      return v .. " => " .. res
    end
    return v
  end

  local function reads_input(n)
    return text(n):gsub("^std::", ""):match "^cin%s*>>" ~= nil
  end

  local function condition(n, now)
    if n:type() == "condition_clause" then
      n = field(n, "value") or n:named_child(0)
    elseif n:type() == "parenthesized_expression" then
      n = n:named_child(0)
    end
    local v, lit, dyn = ev(n)
    if v and dyn and lit then
      local res = compute("(bool)(" .. lit .. ")")
      if res then
        return v == res and v or v .. " => " .. res
      end
    end
    if now and reads_input(n) then
      return nil
    end
    return used(n)
  end

  -- the new value an assignment / ++ is about to produce
  local function next_value(e)
    local t = e:type()
    if t == "update_expression" then
      local v, lit = ev(field(e, "argument"))
      if lit then
        local op = text(field(e, "operator")):sub(1, 1)
        return ("%s %s 1"):format(v, op), ("(%s %s 1)"):format(lit, op), true
      end
    elseif t == "assignment_expression" then
      local op = text(field(e, "operator"))
      local rv, rl, rd = ev(field(e, "right"))
      if op == "=" then
        return rv, rl, rd
      end
      local v, lit = ev(field(e, "left"))
      if lit and rl then
        op = op:sub(1, -2)
        if field(e, "right"):type() == "binary_expression" then
          rv = "(" .. rv .. ")"
        end
        return ("%s %s %s"):format(v, op, rv), ("(%s %s %s)"):format(lit, op, rl), true
      end
    end
  end

  local function target_of(e)
    return field(e, e:type() == "update_expression" and "argument" or "left")
  end

  local function statement(e, now)
    local t = e:type()
    if t == "assignment_expression" or t == "update_expression" then
      local target = target_of(e)
      if now then
        local shown = with_result(next_value(e))
        return shown and text(target) .. " = " .. shown or used(field(e, "right") or e)
      end
      local v = show_value(target)
      return v and text(target) .. " = " .. v
    end
    if now and reads_input(e) then
      return nil -- about to be read, so there's no value yet
    end
    return used(e)
  end

  -- paused on a `for` line: are we at "init", "condition" or "step"?
  -- Work out the loop variable first, then test the condition with it.
  local function for_line(n)
    local init, cond, step = field(n, "initializer"), field(n, "condition"), field(n, "update")
    local col = (frame.column or 1) - 1
    local lead
    if init and contains(init, cur_row, col) then
      if init:type() ~= "declaration" then
        return nil
      end
      for _, d in ipairs(init:field "declarator") do
        local name_node, value = field(d, "declarator"), field(d, "value")
        if not name_node or not value then
          return nil
        end
        local v, lit, dyn = ev(value)
        if dyn then
          v = compute(lit)
        end
        if not v or not lit then
          return nil
        end
        local ty = text(field(init, "type"))
        local name = text(name_node)
        P.override[name] = { v, ty == "auto" and lit or ("((%s)%s)"):format(ty, lit) }
        lead = (lead and lead .. ", " or "") .. name .. " = " .. v
      end
    elseif step and not (cond and contains(cond, cur_row, col)) then
      -- coming back round: g++ marks the pending step at the word `for` itself
      local v, lit = next_value(step)
      local res, res_lit = compute(lit)
      if not res then
        return nil
      end
      local target = target_of(step)
      lead = ("%s = %s => %s"):format(text(target), v, res)
      if target:type() == "identifier" then
        P.override[text(target)] = { res, res_lit }
      end
    end
    local c = cond and condition(cond, true)
    return lead and c and lead .. "; " .. c or lead or c
  end

  -- walk the function and collect a comment for each row that should have one
  function P.collect(fn, want)
    local rows = {}
    local function add(row, s)
      if s and want(row) then
        rows[row] = rows[row] and rows[row] .. "; " .. s or s
      end
    end

    local function declaration(n, row, now)
      for _, d in ipairs(n:field "declarator") do
        local value = d:type() == "init_declarator" and field(d, "value")
        if value then
          for name, id in pairs(names_of(d, {})) do
            if now then
              local shown = with_result(ev(value))
              add(row, shown and name .. " = " .. shown or used(value))
            elseif visible(name, id) then
              local v = show_value(id)
              add(row, v and name .. " = " .. v)
            end
          end
        end
      end
    end

    local function visit(n)
      local t = n:type()
      local row = n:start()
      local now = row == cur_row
      if FN[t] and n:id() ~= fn:id() then
        return
      end
      if t == "for_statement" then
        if want(row) then
          local c = field(n, "condition")
          if now then
            add(row, for_line(n))
            P.override = {}
          elseif c and contains(n, cur:start()) then
            add(row, condition(c)) -- only while still inside the loop
          end
        end
        local body = field(n, "body")
        return body and visit(body)
      elseif t == "for_range_loop" then
        local d, body = field(n, "declarator"), field(n, "body")
        local r, c = cur:start()
        if want(row) and not now and d and body and contains(body, r, c) then
          for name in pairs(names_of(d, {})) do
            local resp = ask(name)
            add(row, resp and name .. " = " .. (scalar(resp, name) or resp.result))
          end
        end
        return body and visit(body)
      elseif t == "if_statement" or t == "while_statement" or t == "do_statement" then
        local c = field(n, "condition")
        local crow = c and c:start()
        if c and want(crow) then
          add(crow, condition(c, crow == cur_row))
        end
      elseif t == "switch_statement" then
        add(row, want(row) and used(field(n, "condition")))
      elseif t == "return_statement" then
        local e = n:named_child(0)
        if e and want(row) then
          add(row, with_result(ev(e)) or used(e))
        end
        return
      elseif t == "declaration" then
        return want(row) and declaration(n, row, now)
      elseif t == "expression_statement" then
        local e = n:named_child(0)
        if e and want(row) then
          add(row, statement(e, now))
        end
        return
      end
      for c in n:iter_children() do
        if c:named() then
          visit(c)
        end
      end
    end
    visit(field(fn, "body") or fn)
    return rows
  end

  return P
end

-- ---------------------------------------------------------------- entry point
local function update(session, gen)
  local frame = session.current_frame
  local path = frame and frame.source and frame.source.path
  local buf = path and vim.fn.bufnr(path) or -1
  if buf < 0 or not vim.api.nvim_buf_is_loaded(buf) then
    return
  end
  local ok, parser = pcall(vim.treesitter.get_parser, buf, "cpp")
  if not ok or not parser then
    return
  end
  local root = parser:parse()[1]:root()
  local row = frame.line - 1
  local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
  local col = math.max((frame.column or 1) - 1, #line:match "^%s*")
  local cur = root:named_descendant_for_range(row, col, row, col)
  local fn = cur and find_up(cur, FN)
  if not fn then
    return
  end

  -- rows below the paused line only count once their loop has gone round
  local depth = 0
  for _, th in pairs(session.threads or {}) do
    if th.id == session.stopped_thread_id then
      depth = #(th.frames or {})
    end
  end
  for d in pairs(wrapped) do
    if d > depth then
      wrapped[d] = nil
    end
  end
  local w = wrapped[depth]
  if not w or w.fn ~= frame.name then
    w = { fn = frame.name, loops = {} }
    wrapped[depth] = w
  end
  local again = {}
  local n = cur
  while n and n:id() ~= fn:id() do
    if LOOPS[n:type()] then
      local r1, _, r2 = n:range()
      if w.row and w.row >= row and w.row <= r2 and not (w.row == row and row == r1) then
        w.loops[r1] = true
      end
      if w.loops[r1] then
        again[#again + 1] = { r1, r2 }
      end
    end
    n = n:parent()
  end
  w.row = row

  local function want(r)
    if r <= row then
      return true
    end
    for _, l in ipairs(again) do
      if r >= l[1] and r <= l[2] then
        return true
      end
    end
    return false
  end

  local rows = new_pass(session, frame, buf, cur, row).collect(fn, want)
  if gen ~= generation or not vim.api.nvim_buf_is_valid(buf) then
    return -- the program has moved on since
  end
  clear_marks()
  local look = require("configs.debug_config").get().comments
  for r, s in pairs(rows) do
    s = s:gsub("%s+", " ")
    if vim.fn.strchars(s) > look.max_length then
      s = vim.fn.strcharpart(s, 0, look.max_length - 3) .. "..."
    end
    vim.api.nvim_buf_set_extmark(buf, ns, r, 0, {
      virt_text = { { "  // " .. s, r == row and look.current_color or look.past_color } },
      virt_text_pos = "eol",
      hl_mode = "combine",
      priority = 200,
    })
  end
end

-- redo the comments for the line we're paused on
function M.refresh()
  local session = require("dap").session()
  if session and session.stopped_thread_id then
    require("dap").listeners.after.scopes["dap_inline"](session)
  end
end

function M.setup()
  local dap = require "dap"
  -- fires on every pause, and when you pick another stack frame
  dap.listeners.after.scopes["dap_inline"] = function(session)
    if not require("configs.debug_config").get().comments.enabled then
      return clear_marks()
    end
    generation = generation + 1
    local gen = generation
    vim.defer_fn(function()
      if gen ~= generation or not session.stopped_thread_id then
        return
      end
      local ok, err = coroutine.resume(coroutine.create(update), session, gen)
      if not ok then
        vim.notify("inline values: " .. tostring(err), vim.log.levels.WARN)
      end
    end, 40)
  end
  -- a value was edited in the variables window
  dap.listeners.after.setVariable["dap_inline"] = vim.schedule_wrap(M.refresh)
  dap.listeners.after.setExpression["dap_inline"] = vim.schedule_wrap(M.refresh)
  for _, event in ipairs { "event_terminated", "event_exited", "disconnect" } do
    dap.listeners.after[event]["dap_inline"] = function()
      vim.schedule(M.clear)
    end
  end
end

return M
