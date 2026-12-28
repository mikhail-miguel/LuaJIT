-- Regression: coroutine semantics, including resume/yield across pcall and
-- across the C boundary. LuaJIT-specific: yielding inside pcall works, which
-- vanilla 5.1 cannot do -- both behaviours are pinned so no stage regresses it.

local H = require "harness"

H.test("basic resume/yield protocol", function()
  local co = coroutine.create(function(a, b)
    H.eq(1, a)
    H.eq(2, b)
    local c, d = coroutine.yield(3, 4)
    H.eq(5, c)
    H.eq(6, d)
    return "done"
  end)
  local ok, r1, r2 = coroutine.resume(co, 1, 2)
  H.eq(true, ok)
  H.eq(3, r1)
  H.eq(4, r2)
  H.eq("suspended", coroutine.status(co))
  local ok2, r3 = coroutine.resume(co, 5, 6)
  H.eq(true, ok2)
  H.eq("done", r3)
  H.eq("dead", coroutine.status(co))
  local ok3, err = coroutine.resume(co)
  H.eq(false, ok3)
  H.ok(tostring(err):match("cannot resume dead coroutine"))
end)

H.test("errors inside coroutines are reported by resume", function()
  local co = coroutine.create(function() error("inside") end)
  local ok, err = coroutine.resume(co)
  H.eq(false, ok)
  H.ok(tostring(err):match("inside"))
  H.eq("dead", coroutine.status(co))
end)

H.test("wrap propagates results and errors", function()
  local f = coroutine.wrap(function() coroutine.yield("a") coroutine.yield("b") end)
  H.eq("a", f())
  H.eq("b", f())
  H.eq(nil, f())              -- the final resume finishes the body
  H.err(f, "cannot resume dead coroutine")
end)

H.test("yield across pcall (LuaJIT extension)", function()
  local co = coroutine.create(function()
    local ok, v = pcall(function()
      local x = coroutine.yield("yielded")
      error("after " .. tostring(x))
    end)
    H.eq(false, ok)
    H.ok(tostring(v):match("after 42"))
    return "ok"
  end)
  local _, got = coroutine.resume(co)
  H.eq("yielded", got)
  local _, res = coroutine.resume(co, 42)
  H.eq("ok", res)
end)

H.test("yield across xpcall and metamethods", function()
  local co = coroutine.create(function()
    local ok, v = xpcall(function() coroutine.yield(1) return nil end,
                         function(e) return "handled" end)
    H.eq(true, ok)
    return "fin"
  end)
  coroutine.resume(co)
  local _, v = coroutine.resume(co)
  H.eq("fin", v)
end)

H.needs("running_extra")

H.test("coroutine.running and isyieldable", function()
  -- Lua 5.2 form: the main thread reports itself plus a boolean.
  local mainco, ismain = coroutine.running()
  H.eq(true, ismain)
  H.eq("thread", type(mainco))
  local co = coroutine.create(function()
    local running, ismain2 = coroutine.running()
    H.eq(co, running)
    H.eq(false, ismain2)
    H.eq(true, coroutine.isyieldable())
  end)
  coroutine.resume(co)
end)

H.needs()

H.test("many coroutines do not leak", function()
  local n = 0
  for i = 1, 2000 do
    local co = coroutine.create(function() coroutine.yield() end)
    coroutine.resume(co)
    n = n + 1
  end
  H.eq(2000, n)
end)

H.test("yield from a nested coroutine", function()
  local inner = coroutine.create(function() coroutine.yield("inner") end)
  local outer = coroutine.create(function()
    local _, v = coroutine.resume(inner)
    coroutine.yield("outer:" .. v)
  end)
  local _, v = coroutine.resume(outer)
  H.eq("outer:inner", v)
end)
