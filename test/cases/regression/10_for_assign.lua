-- Regression: the for-loop control variable is writable in Lua 5.1.
--
-- This is the conflict test ADR-027 asks for: Lua 5.5 rejects `i = ...` inside
-- a for at compile time ("attempt to assign to const variable 'i'"), and the
-- classic hand-rolled step (`if cond then i = i + 2 end`) is valid code today.
-- The reference refuses this whole file, so the assignments live in source
-- strings compiled at run time: that keeps this file loadable in a build with
-- LUAJIT_ENABLE_LUA55COMPAT (ADR-029), where the parser refuses them.
--
-- Contract of this file:
--   * default build: the two idioms compile and run, with the exact results
--     Lua 5.1 gives (pinned here, so the day the rule is enabled by default the
--     suite says exactly what broke).
--   * LUAJIT_ENABLE_LUA55COMPAT: the *only* skipped test is the one above,
--     with the flag named in the reason; everything else still runs.
--   * the rule is the one of the reference: only the first variable of a for,
--     numeric or generic, is read-only; the others stay writable, and a `local`
--     of the same name inside the body still shadows it.

local H = require "harness"

local load_s = loadstring or load
-- Does this build apply the 5.5 rule? Asked of the parser, not of the build.
local RO = H.features.for_readonly

local WHY = "the for control variable is read-only in this build: "
  .. "LUAJIT_ENABLE_LUA55COMPAT (ADR-029), or plain Lua 5.5"

local NUMERIC_ASSIGN = [[
  local seen = {}
  for i = 1, 3 do
    seen[#seen + 1] = i
    i = i + 10           -- rebinds the loop-local copy only
    seen[#seen + 1] = -i
  end
  return table.concat(seen, ",")
]]

local NUMERIC_STEP = [[
  local visited = {}
  for i = 1, 6 do
    visited[#visited + 1] = i
    if i == 2 then i = i + 2 end
  end
  return table.concat(visited, ",")
]]

local GENERIC_ASSIGN = [[
  local n = 0
  for k, v in pairs({a = 1}) do
    k = "rewritten"
    v = 99
    n = n + 1
  end
  return n
]]

H.test_if(not RO, "5.1: assigning to the for control variable is allowed",
function()
  H.eq("1,-11,2,-12,3,-13", assert(load_s(NUMERIC_ASSIGN))())
  -- The same idiom used to skip iterations: the classic hand-rolled step.
  H.eq("1,2,3,4,5,6", assert(load_s(NUMERIC_STEP))())
  -- 5.5 makes the first variable of a generic for const and leaves the others
  -- writable; 5.1 lets you write both. Pinned as shipped.
  H.eq(1, assert(load_s(GENERIC_ASSIGN))())
end, {reason = WHY})

H.test("5.1/5.5: the other variables of a generic for stay writable", function()
  local sum = 0
  for _, v in ipairs({1, 2, 3}) do
    v = v * 10
    sum = sum + v
  end
  H.eq(60, sum)

  local n = 0
  for k, v in pairs({a = 1, b = 2}) do
    v = 0
    n = n + 1
  end
  H.eq(2, n)
end)

H.test("5.1/5.5: reading the control variable and shadowing it stay allowed",
function()
  local seen = {}
  for i = 1, 3 do
    local i = i * 10      -- a new local: shadowing is not assignment
    i = i + 1
    seen[#seen + 1] = i
  end
  H.eq("11,21,31", table.concat(seen, ","))

  local acc = 0
  for k = 1, 3 do
    acc = acc + k
  end
  H.eq(6, acc)
end)

H.test("5.5: the control-variable rule is the one this build ships", function()
  local numeric, numerr = load_s("for i = 1, 2 do i = 2 end")
  local generic, generr = load_s("for k, v in pairs({}) do k = 1 end")
  local nested, nestederr =
    load_s("for i = 1, 2 do local f = function() i = 1 end end")
  local second = load_s("for k, v in pairs({}) do v = 1 end")
  local shadow = load_s("for i = 1, 2 do local i = 1; i = 2 end")
  if RO then
    H.eq(nil, numeric)
    H.ok(numerr and numerr:find("attempt to assign to const variable 'i'",
      1, true) ~= nil, tostring(numerr))
    H.eq(nil, generic)
    H.ok(generr and generr:find("attempt to assign to const variable 'k'",
      1, true) ~= nil, tostring(generr))
    H.eq(nil, nested)
    H.ok(nestederr and nestederr:find("attempt to assign to const variable 'i'",
      1, true) ~= nil, tostring(nestederr))
  else
    H.ok(numeric, tostring(numerr))
    H.ok(generic, tostring(generr))
    H.ok(nested, tostring(nestederr))
  end
  -- Same in both builds, like the reference: the second variable and a shadow
  -- of the control variable are fine.
  H.ok(second, tostring(second))
  H.ok(shadow, tostring(shadow))
end)
