-- Lua 5.5 collectgarbage("param"): incremental parameters that exist in
-- LuaJIT are readable and writable; generational-only parameters remain
-- explicitly unsupported.

local H = require "harness"

H.test("55: collectgarbage param reads and writes pause", function()
  local old = collectgarbage("param", "pause")
  H.ok(type(old) == "number")
  H.eq(old, collectgarbage("param", "pause", old))

  collectgarbage("param", "pause", 123)
  H.eq(123, collectgarbage("param", "pause"))
  collectgarbage("param", "pause", old)
end)

H.test("55: collectgarbage param reads and writes stepmul", function()
  local old = collectgarbage("param", "stepmul")
  H.ok(type(old) == "number")
  H.eq(old, collectgarbage("param", "stepmul", old))

  collectgarbage("param", "stepmul", 234)
  H.eq(234, collectgarbage("param", "stepmul"))
  collectgarbage("param", "stepmul", old)
end)

H.test("55: collectgarbage param accepts all 5.5 names", function()
  for _, name in ipairs({
    "minormul", "majorminor", "minormajor",
    "pause", "stepmul", "stepsize",
  }) do
    local value = collectgarbage("param", name)
    H.ok(type(value) == "number", name)
  end
  H.eq(-1, collectgarbage("param", "minormul"))
  H.eq(-1, collectgarbage("param", "majorminor"))
  H.eq(-1, collectgarbage("param", "minormajor"))
  H.eq(-1, collectgarbage("param", "stepsize"))
end)

H.test("55: collectgarbage param rejects unknown names", function()
  H.err(function()
    collectgarbage("param", "not-a-gc-param")
  end)
end)
