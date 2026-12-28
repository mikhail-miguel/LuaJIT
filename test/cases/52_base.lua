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
  -- BEHAVIOUR-PIN(5.2): LuaJIT stores the environment table, so nil is
  -- rejected; Lua 5.2/5.4 accept any value as a user value.
  H.err(function() debug.setuservalue(u, nil) end)
end)

H.test("52: debug.getuservalue tolerates non-userdata", function()
  H.eq(nil, debug.getuservalue({}))
  H.eq(nil, debug.getuservalue("str"))
  H.err(function() debug.setuservalue({}, {}) end)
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

H.test("52: collectgarbage exposes query options", function()
  local ok, v = pcall(collectgarbage, "isrunning")
  H.eq(true, ok)
  H.eq("boolean", type(v))
  H.ok(collectgarbage("count") > 0)
end)
