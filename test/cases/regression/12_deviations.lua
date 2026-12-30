-- Declared deviations, pinned.
--
-- Every test here asserts behaviour that intentionally differs from the Lua
-- reference. The point is not that the behaviour is right: it is that it is
-- *fixed* -- an accidental change becomes a failing test instead of a silent
-- drift -- and that each deviation carries the document that justifies it.
--
-- The tests are written in the reference's terms, so a future implementation
-- that removes the deviation is expected to change these tests together with
-- the ADR that declares them.
--
--   1. DEBT-006 / ADR-020(b): `coroutine.yield` inside `__close` is refused.
--      The close path enters the VM through a C call, so yielding would cross a
--      C boundary; Lua 5.4 allows it at the end of a normal scope.
--   2. DEBT-007 / ADR-020(a): the `__close` metamethods run by `coroutine.close`
--      execute on the *current* thread, not on the closed coroutine, so
--      `coroutine.running()` inside them answers the closer. Lua 5.4 runs them
--      on the coroutine being closed.
--   3. DEBT-032 / ADR-034: without the opt-in `E` mode modifier, `_ENV` is an
--      ordinary local name, not the 5.2 lexical environment, so a chunk that
--      shadows it keeps reading and writing the function environment. The E mode
--      and its lexical contracts are covered separately in `cases/52_env.lua`.
--   4. DEBT-052 / ADR-036: the argument error of a fast function called from a
--      Lua function answers `to '?'` instead of naming the function. The same
--      text comes out of the upstream base commit `b82d612`. Outside the suite,
--      where the error escapes to the top level (`luajit -e 'math.floor("x")'`),
--      the name **is** resolved -- that half cannot be observed from a test,
--      because pcall is what makes the caller a Lua frame.
--
--   5. DEBT-031 / ADR-039: `debug.getinfo` has no `'t'` option, so
--      `debug.getinfo(level, "t").istailcall` is not available at all. Lua 5.4
--      answers it for every frame, which needs a per-frame tail-call marker
--      that the LuaJIT frame format has no room for: the frame slot spends all
--      its bits on the frame type (2) and the PC (the rest), and there is no
--      spare slot to add. The option is refused with the standard argument
--      error, so a tool sees "unsupported" instead of a silently wrong `false`.
--
-- The first two are inside a loop-free body on purpose: they must not depend on
-- what the trace compiler does with `<close>` (see DEBT-002).

local H = require "harness"

--------------------------------------------------------------------------
-- 1. yield inside __close (DEBT-006)
--------------------------------------------------------------------------

H.test("deviation: yield inside __close raises the C-boundary error", function()
  local co = coroutine.create(function()
    local x <close> = setmetatable({}, {
      __close = function() coroutine.yield("from close") end,
    })
    return "body done"
  end)
  local ok, err = coroutine.resume(co)
  H.eq(false, ok)
  H.ok(tostring(err):find("attempt to yield across C-call boundary", 1, true) ~= nil,
       tostring(err))
  -- The coroutine is dead, not suspended waiting for a resume that can happen.
  H.eq("dead", coroutine.status(co))
end)

--------------------------------------------------------------------------
-- 2. the thread that runs __close in coroutine.close (DEBT-007)
--------------------------------------------------------------------------

H.needs("coroutine_close")

H.test("deviation: coroutine.close runs __close on the closing thread", function()
  local main = coroutine.running()
  local where
  local co = coroutine.create(function()
    local x <close> = setmetatable({}, {
      __close = function() where = coroutine.running() end,
    })
    coroutine.yield("suspended with a pending <close>")
  end)
  H.eq(true, coroutine.resume(co))
  H.eq(true, coroutine.close(co))
  -- The deviation: the metamethod saw the closer's thread, not `co`. In 5.4 it
  -- would answer `co` itself.
  H.eq(main, where)
end)

H.needs()

--------------------------------------------------------------------------
-- 3. _ENV without E is a plain local (DEBT-032, ADR-034)
--------------------------------------------------------------------------

H.test("deviation: without E, `local _ENV` does not isolate globals", function()
  -- This pins the legacy path, not an absence of the feature: `_ENV` is a local
  -- name like any other without the opt-in modifier, and the assignment below
  -- leaks to the real globals. The lexical path is tested with E in 52_env.lua.
  rawset(_G, "deviation_env_marker", nil)
  local f = assert(load([[
    local _ENV = { marker = 1 }
    deviation_env_marker = 5
    return _ENV.marker
  ]], "c", "t"))
  H.eq(1, (f()))
  H.eq(5, rawget(_G, "deviation_env_marker"), "the write went to the globals")
  rawset(_G, "deviation_env_marker", nil)
end)

H.test("deviation: without E, load() keeps the function environment", function()
  rawset(_G, "deviation_env_marker", 42)
  local env = setmetatable({marker = 7}, {__index = _G})
  local f = assert(load("return marker, deviation_env_marker", "c", "t", env))
  local marker, inherited = f()
  H.eq(7, marker, "the chunk reads its own environment")
  H.eq(42, inherited, "and falls back to the globals through the metatable")
  rawset(_G, "deviation_env_marker", nil)
end)

--------------------------------------------------------------------------
-- 4. Argument errors of fast functions (DEBT-052, ADR-036)
--------------------------------------------------------------------------

H.test("deviation: argument error names '?' under a Lua caller", function()
  local ok, err = pcall(function() return math.floor("x") end)
  H.eq(false, ok)
  H.ok(tostring(err):find("bad argument #1 to '?'", 1, true) ~= nil, tostring(err))
  -- Even through pcall without a Lua frame around the call.
  local _, err2 = pcall(math.floor, "x")
  H.ok(tostring(err2):find("bad argument #1 to '?'", 1, true) ~= nil, tostring(err2))
end)

H.test("deviation: the '?' follows the chunk, not the library", function()
  -- A chunk loaded from a string shows the same text, so it is not something
  -- about the interactive `-e` chunk: it is the Lua frame in between.
  local f = assert(load("return table.insert(nil, 1)", "c", "t"))
  local ok, err = pcall(f)
  H.eq(false, ok)
  H.ok(tostring(err):find("bad argument #1 to '?'", 1, true) ~= nil, tostring(err))
  -- The library's own message shape is untouched: caller and number.
  H.ok(tostring(err):find("table expected", 1, true) ~= nil, tostring(err))
end)

--------------------------------------------------------------------------
-- 5. debug.getinfo has no 't' option (DEBT-031, ADR-039)
--------------------------------------------------------------------------

H.test("deviation: debug.getinfo refuses the 't' option", function()
  -- Reference (5.3/5.4): debug.getinfo(1, "t").istailcall is a boolean for
  -- every frame. Here the option does not exist, and it is refused the same
  -- way at every level and inside a tail call, so the answer never depends on
  -- how the call was made.
  local function level1() return debug.getinfo(1, "t") end
  H.err(level1, "invalid option")
  H.err(function() return debug.getinfo(2, "t") end, "invalid option")
  local function tail() return level1() end
  H.err(tail, "invalid option")
  H.err(function() return debug.getinfo(level1, "t") end, "invalid option")
  -- The supported options keep working on the same frame, and "t" is not
  -- silently ignored.
  local i = debug.getinfo(1, "Sl")
  H.eq("Lua", i.what)
  H.ok(type(i.currentline) == "number")
  H.eq(nil, debug.getinfo(1, "Sl").istailcall)
end)
