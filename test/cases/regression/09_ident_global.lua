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
-- does so is valid today. The tests below are the tripwire for that conflict;
-- see ADR-027 (docs/compat/04-decisions.md) and docs/audit/7-evidence.md.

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

-- BEHAVIOUR-PIN(5.5): Lua 5.5 rejects `i = ...` inside a numeric for at compile
-- time. This test asserts the 5.1 behaviour the fork ships today; if the 5.5
-- rule is ever enabled by default, this is the case that must change, and it is
-- the proof that such a change breaks existing code.
H.test("assigning to the numeric for control variable is allowed", function()
  local seen = {}
  for i = 1, 3 do
    seen[#seen + 1] = i
    i = i + 10           -- rebinds the loop-local copy only
    seen[#seen + 1] = -i
  end
  H.eq("1,-11,2,-12,3,-13", table.concat(seen, ","))

  -- The same idiom used to skip iterations: the classic hand-rolled step.
  local visited = {}
  for i = 1, 6 do
    visited[#visited + 1] = i
    if i == 2 then i = i + 2 end
  end
  H.eq("1,2,3,4,5,6", table.concat(visited, ","))
end)

H.test("assigning to for variables of a generic for", function()
  -- 5.5 makes the first (control) variable const and leaves the others
  -- writable; 5.1 lets you write both. Pinned as shipped.
  local keys = 0
  for k, v in pairs({a = 1}) do
    k = "rewritten"
    v = 99
    keys = keys + 1
  end
  H.eq(1, keys)

  local sum = 0
  for _, v in ipairs({1, 2, 3}) do
    v = v * 10
    sum = sum + v
  end
  H.eq(60, sum)
end)
