-- To-be-closed variables ("<close>", Lua 5.4) and the <const> attribute.
--
-- Dual runtime: every expectation here must hold both in this fork and in the
-- Lua 5.4.9 reference used to generate them (`lua54 test/run.lua <file>`).
--
-- The implementation lives in the parser (`FSCOPE_TBC`), in the new `BC_TBC`
-- opcode (register a slot at declaration time), in `lj_state.c` (the per-thread
-- `tbcvec` bookkeeping and the closing order) and in the `BC_UCLO` handler,
-- which now closes both open upvalues and pending to-be-closed variables.
--
-- Cases:
--   * the metamethod is looked up on the value itself (raw `__close`), and the
--     variable is closed in reverse declaration order, at every scope exit:
--     normal end, `break`, `goto`, `return`;
--   * `__close` gets `nil` on normal exit and the pending error object when
--     the scope is being unwound, and an error raised by `__close` replaces
--     the original one;
--   * nil and false need no `__close`; anything else without one raises
--     "variable 'x' got a non-closable value" when the declaration runs;
--   * the value is evaluated before the closability check and is visible to
--     `__close` through upvalues;
--   * `coroutine.close` closes what a suspended coroutine left pending;
--   * `<const>` rejects assignment at compile time and is per-variable, so a
--     `<close>` variable of the same list stays writable.

local H = require "harness"

-- Build a fresh probe table that records every close in `log`.
local function mk(log, name)
  return setmetatable({}, {__close = function(o, err)
    log[#log+1] = name .. "/" .. tostring(err)
  end})
end

H.test("<close> closes at the end of the block, in reverse order", function()
  local log = {}
  do
    local a <close> = mk(log, "a")
    local b <close> = mk(log, "b")
    log[#log+1] = "body"
  end
  H.eq("body b/nil a/nil", table.concat(log, " "))
end)

H.test("<close> runs on break, goto and return", function()
  local log = {}
  for i = 1, 2 do
    local x <close> = mk(log, "loop" .. i)
    if i == 1 then break end
  end
  H.eq("loop1/nil", table.concat(log, " "))

  log = {}
  do
    local g <close> = mk(log, "g")
    goto out
  end
  ::out::
  H.eq("g/nil", table.concat(log, " "))

  log = {}
  local function f()
    local r <close> = mk(log, "r")
    return "value"
  end
  H.eq("value", f())
  H.eq("r/nil", table.concat(log, " "))
end)

H.test("<close> is per iteration and sees later values", function()
  local log = {}
  local seen = {}
  for i = 1, 3 do
    local h <close> = setmetatable({}, {__close = function() seen[#seen+1] = i end})
  end
  H.eq("1 2 3", table.concat(seen, " "))
  -- A <close> variable lives until the end of its block, so the body still
  -- runs with it open; the close happens afterwards (5.4: a to-be-closed
  -- variable is also a constant).
  local ok = false
  do
    local first <close> = setmetatable({}, {__close = function() ok = true end})
    local second = 42
    H.eq(42, second)
  end
  H.eq(true, ok)
end)

H.test("__close receives the pending error and may replace it", function()
  -- Unwinding: the error object is passed on; a failing __close wins.
  local log = {}
  local ok, err = pcall(function()
    local x <close> = mk(log, "quiet")
    error("boom", 0)
  end)
  H.eq(false, ok)
  H.eq("boom", err)
  H.eq("quiet/boom", table.concat(log, " "))

  local ok2, err2 = pcall(function()
    local x <close> = setmetatable({}, {__close = function() error("closefail", 0) end})
    error("boom", 0)
  end)
  H.eq(false, ok2)
  H.eq("closefail", err2)

  -- A __close that swallows the error does not stop the unwinding.
  local ok3, err3 = pcall(function()
    local x <close> = setmetatable({}, {__close = function(o, e) log[#log+1] = tostring(e) end})
    error("boom", 0)
  end)
  H.eq(false, ok3)
  H.eq("boom", err3)
end)

H.test("<close> closes on every iteration of repeat and backward goto", function()
  -- A repeat body closes on both exits (leaving the loop and looping back); a
  -- backward goto has to close before jumping too.
  local log = {}
  local i = 0
  repeat
    i = i + 1
    local a <close> = mk(log, "a" .. i)
    if i == 3 then break end
  until i >= 5
  H.eq("a1/nil a2/nil a3/nil", table.concat(log, " "))

  log = {}
  local k = 0
  ::top::
  k = k + 1
  do
    local e <close> = mk(log, "e" .. k)
    if k < 3 then goto top end
  end
  H.eq("e1/nil e2/nil e3/nil", table.concat(log, " "))
end)

H.test("a scope with <close> does not tail-call", function()
  -- The reference keeps the pending variables until the callee returns, so
  -- `return inner()` cannot reuse the frame: the inner close comes first.
  local log = {}
  local function inner()
    local d <close> = mk(log, "d")
    return "R"
  end
  local function outer()
    local c <close> = mk(log, "c")
    return inner()
  end
  H.eq("R", outer())
  H.eq("d/nil c/nil", table.concat(log, " "))
end)

H.test("nil and false are accepted without __close", function()
  H.noerr(function()
    local a <close> = nil
    local b <close> = false
    H.eq(nil, a)
    H.eq(false, b)
  end)
end)

H.test("a value without __close raises at the declaration", function()
  local err = H.err(function() local y <close> = 1 end,
    "variable 'y' got a non%-closable value")
  -- The reference adds the position of the declaration.
  H.ok(tostring(err):find("^.-:%d+: "), "expected a position prefix in " .. tostring(err))

  H.err(function() local t <close> = {} end, "non%-closable")
  -- The error is catchable, so the enclosing scope keeps working.
  local ok = pcall(function() local z <close> = "str" end)
  H.eq(false, ok)
end)

H.needs("coroutine_close")

H.test("coroutine.close closes what a suspended coroutine left pending", function()
  local log = {}
  local co = coroutine.create(function()
    local a <close> = mk(log, "co-a")
    coroutine.yield()
    log[#log+1] = "unreachable"
  end)
  H.eq(true, (coroutine.resume(co)))
  H.eq(true, (coroutine.close(co)))
  H.eq("co-a/nil", table.concat(log, " "))
  local ok2, err2 = coroutine.resume(co)
  H.eq(false, ok2)
  H.ok(tostring(err2):find("dead"), "expected 'dead coroutine', got " .. tostring(err2))
end)

H.needs()

H.test("<const> rejects assignment at compile time", function()
  local a <const> = 1
  H.eq(1, a)
  local chunk, cerr = load("local c <const> = 1; c = 2")
  H.eq(nil, chunk)
  H.ok(tostring(cerr):lower():find("const"),
    "expected a const diagnostic, got " .. tostring(cerr))
  -- A <const> and a plain local in the same list are independent.
  local fixed <const>, mutable = 1, 2
  mutable = 3
  H.eq(3, mutable)
  H.eq(1, fixed)
  -- ...and a <close> variable is constant too, even though it is not <const>.
  local cchunk, ccerr = load("local c <close> = nil; c = 2")
  H.eq(nil, cchunk)
  H.ok(tostring(ccerr):lower():find("const"),
    "expected a const diagnostic for <close>, got " .. tostring(ccerr))
end)

H.test("<close> and <const> coexist with closures and error handlers", function()
  local log = {}
  local function wrap(v)
    local x <close> = v
    return function() return x end
  end
  local getter = wrap(mk(log, "w"))
  H.ok(type(getter()) == "table", "the value is still reachable via the closure")
  H.eq("w/nil", table.concat(log, " "))
end)

-- DEBT-053: with the JIT on, a `<close>` variable declared inside a loop that
-- becomes hot corrupts the frame -- `local x <close> = t` with a reused object
-- returns a wrong count, and `local x <close> = nil` segfaults (measured on
-- this tree and on the stage-6 commit, so the defect predates the Lua 5.5
-- work). The reproduction is in the catalogue. What is correct today is the
-- interpreted path, pinned here: the bookkeeping per iteration (register,
-- close, repeat) has to survive a hot-count loop, and a fix must not change
-- these numbers.
H.test("<close> inside a loop: the interpreted result is correct (DEBT-053)",
function()
  local jiton = jit and jit.status()
  local function body(n)
    local closes = 0
    local t = setmetatable({}, {__close = function() closes = closes + 1 end})
    local s = 0
    for i = 1, n do
      local x <close> = t
      s = s + 1
    end
    return s, closes
  end
  local function nilbody(n)
    local s = 0
    for i = 1, n do
      local x <close> = nil
      s = s + 1
    end
    return s
  end
  if jit then jit.off(); jit.flush() end
  local s, closes = body(200)
  H.eq(200, s)
  H.eq(200, closes)
  H.eq(200, nilbody(200))
  if jit then
    jit.flush()
    if jiton then jit.on() else jit.off() end
  end
end)
