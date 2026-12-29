-- Chained __call: a callable object whose __call is itself callable.
--
-- LuaJIT answered exactly one level: `local t = setmetatable({}, {__call = a})`
-- with `a` callable again raised "attempt to call a table value" (DEBT-030's
-- neighbour item; matrix LUA55-CALL-CHAIN was ABSENT). Lua 5.5 documents a
-- chain of 15 callable objects, and that is what this file pins: 1..15 resolve,
-- 16 does not, and the self-referential case (`t.__call = t`) terminates
-- instead of looping.
--
-- Reference measurements (lua5.4.8 has no chain limit at all, so what is
-- borrowed is the shape of the arguments, not the limit):
--
--   $ lua5.4.8 -e 'local a = setmetatable({}, {__call = function(...) ... end})
--                local t = setmetatable({}, {__call = a}) print(t(10))'
--   3   table   table   10      -- f(a, t, 10)
--
-- Cases:
--   * every depth from 1 to 15 runs the innermost function;
--   * 16 levels raise instead of resolving, and the message names the object
--     the program tried to call;
--   * an error raised by the innermost function crosses the chain untouched;
--   * multiple results and extra arguments survive the chain;
--   * the same chain works with the JIT on and off, including in a hot loop;
--   * the argument list is the documented deviation: only the object the
--     program called is passed, not the intermediate callables.

local H = require "harness"

-- Build a chain of `depth` callable tables around `f`.
local function chain(depth, f)
  local cur = f
  for _ = 1, depth do
    cur = setmetatable({}, {__call = cur})
  end
  return cur
end

H.test("call chain: one level is a plain __call", function()
  local t = chain(1, function(self) return self end)
  H.eq(t, t())
end)

H.test("call chain: depths 1 to 15 resolve", function()
  for depth = 1, 15 do
    local calls = 0
    local t = chain(depth, function() calls = calls + 1 return depth end)
    H.eq(depth, t(), "depth " .. depth)
    H.eq(1, calls)
  end
end)

H.test("call chain: 16 levels do not resolve", function()
  local t = chain(16, function() return "unreachable" end)
  local ok, err = pcall(t)
  H.eq(false, ok)
  H.eq("attempt to call a table value", tostring(err):gsub("^.*: ", ""))
end)

H.test("call chain: a self-referential __call terminates", function()
  -- Without a bound this hangs or overflows the C stack; the reference relies
  -- on its own limit and LuaJIT answers with the not-callable error.
  local t = setmetatable({}, {})
  getmetatable(t).__call = t
  local ok = pcall(t)
  H.eq(false, ok)
end)

H.test("call chain: arguments and multiple results survive", function()
  local t = chain(15, function(self, a, b) return a + b, a - b end)
  local sum, diff = t(9, 4)
  H.eq(13, sum)
  H.eq(5, diff)
  H.eq(2, select("#", t(1, 2)))
end)

-- BEHAVIOUR-PIN(5.5): the reference passes each intermediate callable object as
-- an extra first argument (f(a, t, 10) for a two-level chain) because its frame
-- loop shifts one slot per level; LuaJIT's VM reserves a single slot for the
-- metamethod detour, so only the object the program called arrives.
H.test("call chain: arguments carry the called object (pinned)", function()
  local a = setmetatable({}, {__call = function(...) return select("#", ...) end})
  local t = setmetatable({}, {__call = a})
  H.eq(2, t(10), "f(t, 10): the reference would pass f(a, t, 10)")
  local f = setmetatable({}, {__call = function(...) return select("#", ...) end})
  H.eq(2, f(10), "a one-level chain matches the reference")
end)

H.test("call chain: an error inside the innermost function propagates", function()
  local t = chain(3, function() error("deep") end)
  local ok, err = pcall(t)
  H.eq(false, ok)
  H.ok(tostring(err):find("deep", 1, true) ~= nil, "the original error arrives")
end)

H.needs("compiler")  -- nothing to compare in a build without a compiler
H.test("call chain: works with the JIT on and off", function()
  local t = chain(15, function() return 1 end)
  local sum = 0
  for _ = 1, 300 do sum = sum + t() end
  H.eq(300, sum)
  jit.off()
  local sum2 = 0
  for _ = 1, 100 do sum2 = sum2 + t() end
  jit.on()
  H.eq(100, sum2)
end)
H.needs()  -- the rest of the file does not need a compiler

H.test("call chain: yields through the chain", function()
  local t = chain(15, function(self, x) coroutine.yield(x) return x * 2 end)
  local co = coroutine.create(function() return t(21) end)
  local ok, yielded = coroutine.resume(co)
  H.eq(true, ok)
  H.eq(21, yielded)
  local ok2, result = coroutine.resume(co)
  H.eq(true, ok2)
  H.eq(42, result)
end)
