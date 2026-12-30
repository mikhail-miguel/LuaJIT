-- Probe: the Lua 5.5 read-only for-loop control variable.
-- Run under the Lua 5.5.1 reference and under a fork built with
-- LUAJIT_ENABLE_LUA55COMPAT; the outputs must be identical (ADR-029,
-- docs/audit/7-evidence.md section 5.3).
-- The name of the function in an argument-error message is not involved here:
-- these are compile-time diagnostics, which carry the chunk name and line.
local cases = {
  {"numeric: i = i + 1",          "for i = 1, 2 do i = i + 1 end"},
  {"numeric: i, x = 1, 2",        "for i = 1, 2 do i, x = 1, 2 end"},
  {"numeric: upvalue",            "for i = 1, 2 do local f = function() i = 1 end end"},
  {"numeric: shadow allowed",     "for i = 1, 2 do local i = 1; i = 2 end"},
  {"numeric: read and use",       "for i = 1, 2 do local x = i end"},
  {"numeric: nested block",       "for i = 1, 2 do if i == 1 then local y = i end end"},
  {"generic: first var (k)",      "for k, v in pairs({}) do k = 1 end"},
  {"generic: second var (v)",     "for k, v in pairs({}) do v = 1 end"},
  {"generic: third var (c)",      "for a, b, c in pairs({}) do c = 1 end"},
}
local load_s = loadstring or load
for _, c in ipairs(cases) do
  local f, err = load_s(c[2], "=probe", "t", setmetatable({}, {__index = _G}))
  if f then
    io.write(string.format("%-26s ok\n", c[1]))
  else
    io.write(string.format("%-26s error %s\n", c[1],
      tostring(err):gsub("^probe:%d+: ", "")))
  end
end
