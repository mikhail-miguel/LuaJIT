-- Opt-in lexical _ENV (DEBT-032 / ADR-034).
--
-- Without the E mode modifier the 5.1 function-environment behaviour is
-- unchanged. With E, free names are compiled as indexes through the lexical
-- _ENV upvalue, including in nested closures.

local H = require "harness"

local OMIT = {}
local function compile(src, env, mode)
  if env == OMIT then
    return load(src, "=env", mode or "tE")
  end
  return load(src, "=env", mode or "tE", env)
end
local function must_load(src, env, mode)
  local f, err = compile(src, env, mode)
  H.ok(f, err)
  return f
end

H.test("52: E reads and writes an explicit environment", function()
  local env = {x = 1}
  local f = must_load("x = x + 1; return x", env)
  H.eq(2, f())
  H.eq(2, env.x)
end)

H.test("52: E distinguishes omitted, nil and non-table environments", function()
  local key = "luajit_env_omitted"
  local old = rawget(_G, key)
  rawset(_G, key, 41)
  local f = must_load("return " .. key, OMIT, "E")
  local ok, value = pcall(f)
  rawset(_G, key, old)
  H.ok(ok)
  H.eq(41, value)

  f = must_load("return x", nil)
  local name, env = debug.getupvalue(f, 1)
  if name ~= "" then H.eq("_ENV", name) end
  H.eq(nil, env)
  H.ok(not pcall(f))

  f = must_load("return x", 123)
  _, env = debug.getupvalue(f, 1)
  H.eq(123, env)
  H.ok(not pcall(f))
end)

H.test("52: E captures and reassigns _ENV in closures", function()
  local env = {x = 1}
  local f = must_load(
    "return function() return function() return x end end", env)()()
  env.x = 7
  H.eq(7, f())

  local outer = must_load(
    "return function(e) _ENV = e; return function() return x end end", env)()
  local inner = outer({x = 9})
  H.eq(9, inner())
  H.eq(7, env.x)
end)

H.test("52: E respects lexical shadowing and scope", function()
  local env = {x = 1}
  local f = must_load([[
    local before, inside, after
    before = function() return x end
    do
      local _ENV = {x = 2}
      inside = function() return x end
    end
    after = function() return x end
    return before, inside, after
  ]], env)
  local a, b, c = f()
  H.eq(1, a())
  H.eq(2, b())
  H.eq(1, c())

  local outer = must_load(
    "return function(_ENV) return function() return x end end", env)()
  H.eq(4, outer({x = 4})())
end)

H.test("52: E supports assignment forms and function declarations", function()
  local env = {a = 1, b = 2}
  local f = must_load("a, b = b, a; a += 3; return a, b", env)
  local x, y = f()
  H.eq(5, x)
  H.eq(1, y)
  H.eq(5, env.a)
  H.eq(1, env.b)

  env = {}
  f = must_load("function f() return 7 end; return f()", env)
  H.eq(7, f())
  H.eq("function", type(env.f))
end)

H.test("52: E integrates with global declarations", function()
  local env = {}
  local f = must_load("local g = 99; global g, h = 3, 4; return g, h", env)
  local x, y = f()
  H.eq(99, x)
  H.eq(4, y)
  H.eq(3, env.g)
  H.eq(4, env.h)

  env = {g = 7}
  f = must_load("global g = g + 1; return g", env)
  H.eq(8, f())
  H.eq(8, env.g)

  env = {x = 8}
  f = must_load("global *; return x", env)
  H.eq(8, f())
end)

H.test("52: E preserves strict and const checks", function()
  local f, err = compile("global g; return missing", {})
  H.eq(nil, f)
  H.ok(err and err:find("not declared", 1, true), err)

  f, err = compile("global g <const>; g = 2", {})
  H.eq(nil, f)
  H.ok(err and err:find("const variable", 1, true), err)

  f, err = compile("global g; return function() return missing end", {})
  H.eq(nil, f)
  H.ok(err and err:find("not declared", 1, true), err)
end)

H.test("52: E works with reader, loadstring and loadfile", function()
  local env = {x = 6}
  local sent = false
  local f = assert(load(function()
    if sent then return nil end
    sent = true
    return "return x"
  end, "=reader", "tE", env))
  H.eq(6, f())

  f = assert(loadstring("return x", "=loadstring", "tE", env))
  H.eq(6, f())

  local path = os.tmpname()
  local function write(src)
    local out = assert(io.open(path, "wb"))
    assert(out:write(src))
    assert(out:close())
  end
  write("return x")
  f = assert(loadfile(path, "tE", env))
  H.eq(6, f())

  write("return luajit_env_file")
  rawset(_G, "luajit_env_file", 12)
  f = assert(loadfile(path, "E"))
  H.eq(12, f())
  rawset(_G, "luajit_env_file", nil)

  write("return x")
  f = assert(loadfile(path, "tE", nil))
  H.ok(not pcall(f))
  os.remove(path)
end)

H.test("52: E rejects bytecode and lexical dumps", function()
  local function expect_dump_error(fn, ...)
    local ok, err = pcall(string.dump, fn, ...)
    H.eq(false, ok)
    H.ok(type(err) == "string" and
      err:find("unable to dump given function", 1, true), err)
  end

  local f = must_load("return x", {x = 1})
  local nested = must_load("return function() return x end", {x = 1})()
  expect_dump_error(f)
  expect_dump_error(f, true)
  expect_dump_error(nested)
  expect_dump_error(nested, true)
  -- The origin bit is metadata, not a dump field; GC color changes must not
  -- erase it or turn a lexical dump into a silently wrong legacy dump.
  collectgarbage("collect")
  expect_dump_error(f)
  expect_dump_error(nested)

  local plain = assert(load("return 5"))
  local dumped = string.dump(plain)
  local g, err = load(dumped, "=dump", "bE", {x = 1})
  H.eq(nil, g)
  H.ok(err)

  g, err = load("return 1", "=mode", "bE", {})
  H.eq(nil, g)
  H.ok(err)

  local reloaded = assert(load(dumped))
  H.eq(5, reloaded())

  -- A name alone is not a marker: a legacy chunk may explicitly declare a
  -- local _ENV; its closures and dumps remain valid when loaded without E.
  local ordinary = assert(load([[
    local _ENV = {x = 3}
    return function() return _ENV.x end
  ]]))
  local ordinary_dump = string.dump(ordinary())
  H.eq("string", type(ordinary_dump))
  H.eq("function", type(assert(load(ordinary_dump))))
  H.eq("string", type(string.dump(ordinary)))
end)

local ffi_ok, ffi = pcall(require, "ffi")
H.test_if(ffi_ok, "52: E resolves FFI through its environment", function()
  local f = must_load(
    "local a = ffi.new('int[2]', {3, 4}); return a[0] + a[1]", {ffi = ffi})
  H.eq(7, f())
end, {reason = "FFI is unavailable"})

H.test("52: E global accesses are correct in hot loops", function()
  local env = {n = 0}
  local f = must_load([[
    return function(k)
      for i = 1, k do n = n + 1 end
      return n
    end
  ]], env)()
  local jiton = jit and jit.status()
  local traced = false
  local function on_trace(event, _, fn)
    if event == "stop" and fn == f then traced = true end
  end
  if jiton then
    jit.flush()
    jit.opt.start("hotloop=1")
    jit.attach(on_trace, "trace")
  end
  H.eq(100, f(100))
  if jiton then
    jit.attach(on_trace)
    H.ok(traced, "the lexical-global loop did not produce a trace")
  end
  -- A trace must not freeze the table or the values read through it.
  env.n = 0
  H.eq(100, f(100))
  env.n = 7
  H.eq(107, f(100))
end)

H.test("52: E debug upvalues and setfenv remain independent", function()
  local a, b = {x = 1}, {x = 2}
  local f = must_load("return x", a)
  local name, value = debug.getupvalue(f, 1)
  H.eq("_ENV", name)
  H.eq(a, value)
  debug.setupvalue(f, 1, b)
  H.eq(2, f())
  setfenv(f, a)
  H.eq(2, f())
  H.eq(a, getfenv(f))

  -- The legacy path still has no lexical upvalue and honors setfenv exactly
  -- as before; E does not change that contract in either direction.
  local legacy = assert(load("return x, _ENV"))
  local legacy_env = {x = 11, _ENV = 12}
  setfenv(legacy, legacy_env)
  local x, env = legacy()
  H.eq(11, x)
  H.eq(12, env)
  H.eq(nil, debug.getupvalue(legacy, 1))

  local plain = assert(load("return 1"))
  H.eq(nil, debug.getupvalue(plain, 1))
end)

H.test("52: E preserves to-be-closed variables", function()
  local closed = 0
  local env = {obj = setmetatable({}, {__close = function() closed = closed + 1 end})}
  local f = must_load("local x <close> = obj; return 7", env)
  H.eq(7, f())
  H.eq(1, closed)
end)
