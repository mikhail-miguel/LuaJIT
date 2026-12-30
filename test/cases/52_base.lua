-- Lua 5.2 compatibility: additive base-library surface.
--
-- Everything here is purely additive: a valid Lua 5.1 program cannot observe
-- these features unless it asks for them. That is why they are enabled by
-- default (see LJ_52LIB in src/lj_arch.h and ADR-001).

local H = require "harness"

-- ---------------------------------------------------------------- rawlen

H.needs("rawlen")

H.test("52: rawlen on strings and tables", function()
  H.eq("function", type(rawlen))
  H.eq(0, rawlen(""))
  H.eq(3, rawlen("abc"))
  H.eq(3, rawlen({1, 2, 3}))
  H.eq(0, rawlen({}))
  H.eq(5, rawlen("\0\0\0\0\0"))
end)

H.test("52: rawlen ignores __len and __index", function()
  local t = setmetatable({1, 2}, {__len = function() return 42 end})
  H.eq(2, rawlen(t), "rawlen must bypass the metamethod")
  local p = setmetatable({}, {__index = function() return 1 end})
  H.eq(0, rawlen(p))
end)

H.test("52: rawlen rejects other types", function()
  H.err(function() return rawlen(1) end)
  H.err(function() return rawlen(nil) end)
  H.err(function() return rawlen(true) end)
  H.err(function() return rawlen() end)
end)

H.test("52: loadstring, reader, loadfile and FFI use lexical _ENV", function()
  if type(loadstring) == "function" then
    local f = assert(loadstring("return x", "=loadstring", "tE", {x = 17}))
    H.eq(17, f())
  end
  if type(load) == "function" then
    local source, consumed = "return x", false
    local reader = assert(load(function()
      if consumed then return nil end
      consumed = true
      return source
    end, "=reader", "tE", {x = 18}))
    H.eq(18, reader())
  end
  if type(loadfile) == "function" then
    local path = os.tmpname()
    local file = assert(io.open(path, "w"))
    file:write("return x")
    file:close()
    local chunk, err = loadfile(path, "tE", {x = 19})
    os.remove(path)
    assert(chunk, err)
    H.eq(19, chunk())
  end
  local ok, ffi = pcall(require, "ffi")
  if ok then
    local f = assert(load('return ffi.sizeof("int32_t")', "=ffi-env", "tE", {ffi = ffi}))
    H.eq(4, f())
  end
end)

H.test_if(type(jit) == "table",
  "52: setfenv remains separate from lexical _ENV",
  function()
    local env = {x = 41}
    local f = assert(load("return x", "=setfenv-env", "tE", env))
    setfenv(f, {x = 99})
    H.eq(41, f())
    H.eq(99, getfenv(f).x)
  end)

H.needs()

-- ------------------------------------------------- coroutine.running

H.needs("running_extra")

H.test("52: coroutine.running reports the main thread", function()
  local co, ismain = coroutine.running()
  H.eq("thread", type(co))
  H.eq(true, ismain)
  H.eq(co, coroutine.running(), "same thread every time")
end)

H.test("52: coroutine.running inside a coroutine", function()
  local inside
  local co = coroutine.create(function()
    inside = {coroutine.running()}
  end)
  coroutine.resume(co)
  H.eq(co, inside[1])
  H.eq(false, inside[2])
end)

H.needs()

H.test("52: one-argument uses of coroutine.running keep working", function()
  local co = coroutine.create(function()
    local running = coroutine.running()
    return running ~= nil
  end)
  local ok, v = coroutine.resume(co)
  H.eq(true, ok)
  H.eq(true, v)
end)

-- ------------------------------------------------------ package.searchers

H.needs("searchers")

H.test("52: package.searchers is an alias of package.loaders", function()
  H.eq("table", type(package.searchers))
  H.eq(package.loaders, package.searchers, "must be the same table, not a copy")
  H.eq(4, #package.searchers)
end)

H.test("52: patching package.searchers affects require", function()
  package.loaded["luajit_searcher_probe"] = nil
  local saved = package.searchers[1]
  local called = false
  package.searchers[1] = function(name)
    called = true
    return saved(name)
  end
  package.preload["luajit_searcher_probe"] = function() return "ok" end
  H.eq("ok", require "luajit_searcher_probe")
  package.searchers[1] = saved
  H.eq(true, called)
end)

H.needs()

-- --------------------------------------------- debug uservalue accessors

H.needs("debug_uservalue")

H.test("52: debug.getuservalue/setuservalue round-trip", function()
  local u = io.tmpfile()   -- a real full userdata
  local env = {tag = "x"}
  H.eq(u, debug.setuservalue(u, env), "5.2 returns the userdata")
  H.eq(env, debug.getuservalue(u))
end)

-- DEBT-029, ADR-038: Lua 5.3 accepts any value. Lua 5.2.4 limits this
-- to tables and nil. Reference output for the same probe:
-- test/tools/refprobe/uservalue.lua under Lua 5.3.6.
H.test("52: the user value holds any value", function()
  local u = io.tmpfile()
  H.eq(nil, debug.getuservalue(u), "unset user value reads as nil")
  for _, v in ipairs({42, -0.5, "", "str", true, false}) do
    H.eq(u, debug.setuservalue(u, v))
    H.eq(v, debug.getuservalue(u), "round-trip of " .. tostring(v))
  end
  debug.setuservalue(u, 42)
  H.eq(42, debug.getuservalue(u))
  debug.setuservalue(u, nil)                 -- nil is a value, not "unset"
  H.eq(nil, debug.getuservalue(u))
end)

H.test("52: the user value keeps object identity", function()
  local u, other = io.tmpfile(), io.tmpfile()
  local t, f = {tag = "t"}, function() end
  local co = coroutine.create(function() end)
  for _, v in ipairs({t, f, co, other}) do
    debug.setuservalue(u, v)
    H.ok(rawequal(v, debug.getuservalue(u)), "same object back")
  end
  -- One value per userdata: the slots do not alias.
  debug.setuservalue(u, 1)
  debug.setuservalue(other, 2)
  H.eq(1, debug.getuservalue(u))
  H.eq(2, debug.getuservalue(other))
end)

H.test("52: the user value is separate from the 5.1 environment", function()
  local u = io.tmpfile()
  local env = {fenv = true}
  debug.setfenv(u, env)
  H.eq(env, debug.getfenv(u), "debug.getfenv sees the environment")
  H.eq(nil, debug.getuservalue(u), "setting the environment sets no user value")
  debug.setuservalue(u, 7)
  H.eq(env, debug.getfenv(u), "a user value does not replace the environment")
  H.eq(7, debug.getuservalue(u))
end)

-- The user value is a traced slot, so the collector has to see it: values must
-- survive while the userdata does (including through the write barrier, when a
-- fresh value lands in an already-black userdata), and must be released when
-- the userdata dies.
H.test("52: the user value is traced by the collector", function()
  local keep = {}
  for i = 1, 200 do
    local u = newproxy()
    debug.setuservalue(u, {i = i, pad = string.rep("x", 40) .. i})
    keep[i] = u
  end
  collectgarbage() collectgarbage()
  for i = 1, #keep do
    local v = debug.getuservalue(keep[i])
    H.ok(type(v) == "table" and v.i == i and v.pad == string.rep("x", 40) .. i,
         "table user value survived a full cycle")
  end
  -- Write barrier: old userdata, fresh value, incremental steps in between.
  local ok = true
  for round = 1, 5 do
    for i = 1, #keep do
      debug.setuservalue(keep[i], {round = round, pad = string.rep("y", 100)})
    end
    collectgarbage("step", 1)
  end
  collectgarbage()
  for i = 1, #keep do
    local v = debug.getuservalue(keep[i])
    if type(v) ~= "table" or v.round ~= 5 then ok = false end
  end
  H.ok(ok, "write barrier kept the fresh values alive")
  -- Dead userdata releases its value.
  local weak = setmetatable({}, {__mode = "kv"})
  do
    local u = newproxy()
    debug.setuservalue(u, {payload = string.rep("z", 64)})
    weak[u] = debug.getuservalue(u)
  end
  collectgarbage() collectgarbage()
  local n = 0
  for _ in pairs(weak) do n = n + 1 end
  H.eq(0, n, "a collected userdata does not keep its user value alive")
end)

H.test("52: debug.getuservalue tolerates non-userdata", function()
  H.eq(nil, debug.getuservalue({}))
  H.eq(nil, debug.getuservalue("str"))
  H.eq(nil, debug.getuservalue(nil))
  H.err(function() debug.setuservalue({}, {}) end)
  H.err(function() debug.setuservalue(io.tmpfile()) end, "value expected",
        "missing value is an argument error")
end)

H.needs()

-- ---------------------------------------------------- 5.2 base semantics

H.test("52: load accepts string chunks with mode and env", function()
  local f = load("return 1 + 1")
  H.eq(2, f())
  f = load("return x", "chunk", "t", {x = 7})
  H.eq(7, f())
  f = load("return ...", "chunk", "t")
  H.eq("a", f("a"))
  local bad, err = load("syntax error here")
  H.eq(nil, bad, "5.2 returns nil plus the message instead of raising")
  H.eq("string", type(err))
  -- The mode argument is enforced: a text chunk cannot be loaded in binary
  -- mode, and a binary chunk cannot be loaded in text mode.
  H.eq(nil, load("return 1", "c", "b"))
  H.eq(nil, load(string.dump(function() return 1 end), "c", "t"))
end)

H.test("52: xpcall passes extra arguments", function()
  local seen
  local ok, v = xpcall(function(a, b) seen = a + b return "fine" end,
                       function(e) return "handler" end, 2, 3)
  H.eq(true, ok)
  H.eq("fine", v)
  H.eq(5, seen)
end)

H.test("52: assert returns every argument", function()
  H.eq(3, select("#", assert(1, 2, 3)))
  local ok, msg = pcall(assert, false, "custom")
  H.eq(false, ok)
  H.eq("custom", msg)
end)

H.needs("gc_modes")
-- BEHAVIOUR-PIN: ADR-019. Lua 5.2 switches modes and returns zero.
H.test("52: GC mode requests always report incremental", function()
  H.eq("incremental", collectgarbage("generational"))
  H.eq("incremental", collectgarbage("incremental"))
end)

H.needs()
H.test("52: read rejects L without consuming input and accepts *L", function()
  local f = assert(io.tmpfile())
  f:write("a\nb\n")
  f:seek("set")
  local saved = io.input()
  io.input(f)
  local ok = pcall(io.read, "L")
  io.input(saved)
  H.eq(false, ok)
  H.err(function() f:read("L") end)
  H.eq("a\n", f:read("*L"))
  H.eq("b\n", f:lines("L")())
  H.eq(nil, f:read("*L"))
  f:close()
end)

H.test("52: collectgarbage exposes query options", function()
  local ok, v = pcall(collectgarbage, "isrunning")
  H.eq(true, ok)
  H.eq("boolean", type(v))
  H.ok(collectgarbage("count") > 0)
end)

-- DEBT-030: a negative index in debug.getlocal names a vararg instead of a
-- local slot. The numbering starts at the FIRST vararg, which is where the
-- catalogue's original evidence got it wrong (it read `-1` as "the last one"
-- and concluded the feature was missing). Measured on lua5.3.6:
--
--   local function f(...) print(debug.getlocal(1,-1), debug.getlocal(1,-2),
--                               debug.getlocal(1,-3)) end f("x","y")
--   (*vararg)  x     (*vararg)  y     nil   nil
--
-- The slots before the varargs keep working (`-1` on a non-vararg function is
-- nil, and the fixed parameters are still reachable by their positive index).
H.test("52: debug.getlocal with a negative index names the varargs", function()
  local function f(...)
    local n1, v1 = debug.getlocal(1, -1)
    local n2, v2 = debug.getlocal(1, -2)
    local n3, v3 = debug.getlocal(1, -3)
    return n1, v1, n2, v2, n3, v3, select("#", ...)
  end
  local n1, v1, n2, v2, n3, v3, count = f("x", "y")
  H.eq("(*vararg)", n1)
  H.eq("x", v1, "-1 is the first vararg")
  H.eq("(*vararg)", n2)
  H.eq("y", v2)
  H.eq(nil, n3, "past the last vararg")
  H.eq(nil, v3)
  H.eq(2, count)
  local empty_name = f()
  H.eq(nil, empty_name, "no varargs, no name")
end)

H.test("52: debug.getlocal negative index needs a vararg function", function()
  local function fixed(a, b)
    local n, v = debug.getlocal(1, -1)
    return n, v, debug.getlocal(1, 1), debug.getlocal(1, 2)
  end
  local n, v, pa, pb = fixed("A", "B")
  H.eq(nil, n)
  H.eq(nil, v)
  H.eq("a", pa, "positive slots are unaffected")
  H.eq("b", pb)
end)

H.test("52: debug.getlocal negative index works through a thread", function()
  -- Run inside a coroutine so that coroutine.running() is a thread in every
  -- build: without the 5.2 library it returns nothing for the main thread.
  local res = {}
  local co = coroutine.create(function(...)
    local th = coroutine.running()
    res[1], res[2] = debug.getlocal(th, 1, -1)
    res[3], res[4] = debug.getlocal(th, 1, -2)
  end)
  local ok = coroutine.resume(co, "p", "q")
  H.eq(true, ok)
  H.eq("(*vararg)", res[1])
  H.eq("p", res[2])
  H.eq("(*vararg)", res[3])
  H.eq("q", res[4])
end)

H.test("52: debug.getlocal negative index inside a hot loop", function()
  local function f(...)
    local n, v = debug.getlocal(1, -1)
    return n, v
  end
  local name, value
  for i = 1, 300 do name, value = f(i, i + 1) end
  H.eq("(*vararg)", name)
  H.eq(300, value)
end)

-- BEHAVIOUR-PIN(5.2): inherited from the LuaJIT frame layout, measured equal on
-- the base commit b82d612 (upstream), so this item does not change it: when the
-- vararg function is reached by a tail call and also has fixed parameters, the
-- vararg pseudo-frame is not the one debug_localname() expects and the lookup
-- gives nil. lua5.3.6 answers "(*vararg)" in both cases below.
H.test("52: debug.getlocal negative index in a tail-called frame (pinned)", function()
  local function tail2(a, ...) return debug.getlocal(1, -1) end
  local function caller2(...) return tail2(0, ...) end
  H.eq(nil, caller2(7), "upstream answers nil here; the reference, (*vararg)")
  -- Forwarding the varargs untouched does work, here and upstream.
  local function tail(...) return debug.getlocal(1, -1), tostring((select(1, ...))) end
  local function caller(...) return tail(...) end
  local name, first = caller(7)
  H.eq("(*vararg)", name)
  H.eq("7", first)
end)


-- --------------------------------------------------------- lexical _ENV
-- Opt-in per chunk: ordinary 5.1 chunks keep global _ENV as an ordinary name.
H.needs("lua52_env")

H.test("52: mode E creates the _ENV chunk upvalue", function()
  local env = {x = 7}
  local f = assert((load or loadstring)("x = x + 1; return _ENV, x", "=env", "tE", env))
  local name, value = debug.getupvalue(f, 1)
  H.eq("_ENV", name)
  H.eq(env, value)
  local got, x = f()
  H.eq(env, got)
  H.eq(8, x)
  H.eq(8, env.x)
  H.eq(_G, assert((load or loadstring)("return _ENV", "=default", "tE"))())
  H.eq(_G, assert((load or loadstring)("return _ENV", "=nil", "tE", nil))())
end)

H.test("52: local _ENV shadows and closures capture lexical environment", function()
  local env = {x = 10}
  local f = assert((load or loadstring)([[
    local _ENV = {x = 42}
    local function inner() return x end
    return inner()
  ]], "=shadow", "tE", env))
  H.eq(42, f())
  local make = assert((load or loadstring)([[
    local a = 3
    return function() return a + x end,
           function(e) _ENV = e end
  ]], "=closure", "tE", env))
  local read, replace = make()
  H.eq(13, read())
  replace({x = 20})
  H.eq(23, read())
end)

H.test_if(type(jit) == "table",
  "52: global declarations keep strictness and const through _ENV", function()
  for _, mode in ipairs({"t", "tE"}) do
    local env = {x = 2}
    local function compile(source)
      return load(source, "=global", mode, env)
    end
    H.eq(2, assert(compile("global x; return x"))())
    H.eq(5, assert(compile("global y = 5; return y"))())
    H.eq(5, env.y)
    H.eq(7, assert(compile("local global = 7; return global"))())
    for _, source in ipairs({
      "global z<const> = 1; z = 2",
      "global x; return missing",
      "global x; missing = 1",
    }) do
      local f, err = compile(source)
      H.eq(nil, f, source)
      H.eq("string", type(err))
    end
    H.eq(9, assert(compile("global *; x = 9; return x"))())
    H.eq(9, env.x)
  end
end)

H.test_if(type(jit) == "table",
  "52: mode without E preserves Lua 5.1 global and setfenv behavior", function()
  local env = {_ENV = 17, x = 11}
  local f = assert((load or loadstring)("return x, _ENV", "=legacy", "t", env))
  H.eq(nil, debug.getupvalue(f, 1), "ordinary chunk has no lexical _ENV upvalue")
  local x, value = f()
  H.eq(11, x)
  H.eq(17, value)
  local legacy = assert(loadstring("return x, _ENV"))
  setfenv(legacy, env)
  local lx, le = legacy()
  H.eq(11, lx)
  H.eq(17, le)
end)

H.test("52: explicit environment and binary-mode policy", function()
  local env = {x = 42}
  local f = assert((load or loadstring)("return x", "=explicit", "tE", env))
  H.eq(42, f())
  if type(jit) == "table" then
    local dumped = assert(string.dump(function() return 42 end))
    H.eq(nil, (load or loadstring)(dumped, "=binary", "bE", env),
         "lexical mode is source-only until bytecode carries an explicit marker")
  end
end)

H.test_if(type(jit) == "table", "52: E provenance survives GC and stripping", function()
  local root = assert(load([[
    return function() return x end, function() return 1 end
  ]], "=dump-env", "tE", {x = 42}))
  local child, plain = root()
  collectgarbage()
  collectgarbage()
  H.eq(42, child())
  for _, f in ipairs({root, child, plain, (assert(load("return 1", "=unused", "tE")))}) do
    for _, strip in ipairs({false, true, "sd"}) do
      local data, err = string.dump(f, strip)
      H.eq(nil, data)
      H.eq("cannot dump lexical _ENV function (mode E)", err)
    end
  end
end)

H.test_if(type(jit) == "table", "52: legacy dumps never infer an environment", function()
  local root = assert(load("return x", "=legacy", "t"))
  local named = assert(load("local _ENV = {}; return function() return _ENV end",
                            "=named", "t"))()
  local n = 42
  local function ordinary() return n end
  H.eq("_ENV", debug.getupvalue(named, 1))
  for _, strip in ipairs({false, true}) do
    local function reload(f)
      local bytes = assert(string.dump(f, strip))
      return assert(load(bytes, "=reload", "b", {x = 17}))
    end
    H.eq(17, reload(root)())
    for _, f in ipairs({named, ordinary}) do
      local copy = reload(f)
      H.eq(nil, copy())
      H.ok(debug.setupvalue(copy, 1, 23))
      H.eq(23, copy())
    end
  end
  H.eq(42, ordinary())
end)

H.test("52: lexical finalizer follows the table GC setting", function()
  local env = {setmetatable = setmetatable, count = 0}
  local make = assert(load([[
    local t = setmetatable({id = 7}, {__gc = function(o)
      count = count + 1
      id = o.id
    end})
  ]], "=gc-env", "tE", env))
  make()
  collectgarbage()
  collectgarbage()
  H.eq(H.features.tabgc and 1 or 0, env.count)
  H.eq(H.features.tabgc and 7 or nil, env.id)
end)

H.test("52: lexical global access remains traceable in a hot loop", function()
  local env = {x = 8}
  local f = assert((load or loadstring)("local s=0; for i=1,10000 do s=s+x end; return s",
                        "=hot-env", "tE", env))
  if type(jit) == "table" and jit.status() then
    jit.flush()
    jit.opt.start("hotloop=1")
    local traced = false
    local function trace_event(what, tr, fn)
      if what == "stop" and fn == f then traced = true end
    end
    jit.attach(trace_event, "trace")
    H.eq(80000, f())
    jit.attach(trace_event)
    H.ok(traced, "the lexical global loop must produce a compiled trace")
  else
    H.eq(80000, f())
  end
  env.x = 9
  H.eq(90000, f())
end)

H.needs()
