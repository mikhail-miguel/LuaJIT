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
--
-- Both are inside a loop-free body on purpose: they must not depend on what the
-- trace compiler does with `<close>` (see DEBT-002).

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
