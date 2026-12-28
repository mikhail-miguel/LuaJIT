-- Regression: `global` is an ordinary identifier, and the for-loop control
-- variable is writable.
--
-- Both facts are pinned *before* the Lua 5.5 work touches the parser, because
-- the 5.5 sources turned out to disagree with what the compatibility inventory
-- assumed ("reserva de palavra"). Measured against the reference (Lua 5.5.1,
-- built from the v5.5.1 tag of the github.com/lua/lua mirror):
--
--   local global = 1 / global = 1 / t.global / f(global) / t:global() /
--   for global = 1, 2 / goto global  ->  all still valid in 5.5
--
--   `global x = 1` is a declaration, and a chunk that contains one is compiled
--   in "all globals must be declared" mode; a chunk without one keeps the 5.1
--   permissive behaviour. So `global` is a *contextual* keyword: it only acts
--   as a keyword in statement position when followed by a Name (or `*`), which
--   is a syntax error in 5.1 today.
--
-- The for-loop control variable is different: 5.5 rejects an assignment to it
-- at compile time ("attempt to assign to const variable 'i'"), and code that
-- does so is valid today. That conflict has its own file,
-- `regression/10_for_assign.lua`, because this one has to stay loadable in a
-- build with LUAJIT_ENABLE_LUA55COMPAT: there the assignment does not compile
-- at all. See ADR-027/ADR-029 (docs/compat/04-decisions.md) and
-- docs/audit/7-evidence.md.

local H = require "harness"

H.test("global works as a local, a parameter and a field name", function()
  local global = 1
  H.eq(1, global)
  global = global + 1
  H.eq(2, global)

  local function id(global)
    return global
  end
  H.eq(3, id(3))

  local t = {global = 10}
  H.eq(10, t.global)
  t.global = t.global * 2
  H.eq(20, t.global)

  local u = {global = function(self) return 7 end}
  H.eq(7, u:global())
end)

H.test("global names a global variable like any other identifier", function()
  H.eq(nil, rawget(_G, "global"))
  global = 42
  H.eq(42, global)
  H.eq(42, _G.global)
  H.eq(42, rawget(_G, "global"))
  _G.global = nil
  H.eq(nil, rawget(_G, "global"))
end)

H.test("global as loop variable, label and call target", function()
  local n = 0
  for global = 1, 3 do
    n = n + global
  end
  H.eq(6, n)

  local jumped = false
  do
    goto global
    ::global::
    jumped = true
  end
  H.ok(jumped, "goto global must reach the ::global:: label")

  local global = function(s)
    return s
  end
  H.eq("x", global("x"))
  H.eq("y", global "y")
  H.eq(2, (function(t) return #t end) {1, 2})
end)
