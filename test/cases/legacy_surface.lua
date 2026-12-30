-- The Lua 5.1 legacy surface must survive every compatibility stage.
--
-- Standing rule (ADR-012): nothing that older Lua versions offered may be
-- removed unless it creates a concrete incompatibility with a newer version.
-- When both an old and a new name exist and they do not conflict, both stay.
-- This file is the executable form of that rule: it fails the moment a stage
-- drops a legacy name, and it also pins the places where LuaJIT deliberately
-- keeps an obsolete name next to its replacement.
--
-- This file is LuaJIT-specific on purpose: it asserts features that Lua 5.2+
-- removed, so it is not meant to run under a reference interpreter.

local H = require "harness"

H.test("legacy: 5.1 math names are all present", function()
  -- Deprecated in 5.2/5.3 and removed later by PUC Lua, kept here forever.
  for _, name in ipairs{"mod", "fmod", "atan2", "log10", "pow", "ldexp", "frexp",
                        "cosh", "sinh", "tanh", "abs", "floor", "ceil", "sqrt",
                        "modf", "deg", "rad", "random", "randomseed"} do
    H.ok(H.has_fn(math, name), "math." .. name)
  end
end)

H.test("legacy: math.mod is an alias of math.fmod, not a replacement", function()
  -- Lua 5.1 shipped math.mod behind LUA_COMPAT_MOD, deprecated but on by
  -- default, as a separate function value. 5.2 removed it; keeping it costs
  -- nothing and old programs keep working.
  H.eq(1, math.mod(7, 3))
  H.eq(-1, math.mod(-7, 3))
  H.eq(math.fmod(-7, 3), math.mod(-7, 3))
  H.eq(0, math.mod(6, 3))
  H.neq(math.fmod, math.mod, "5.1 had two distinct function values")
end)

H.test("legacy: the 5.1 table library is complete", function()
  for _, name in ipairs{"getn", "setn", "foreach", "foreachi", "maxn",
                        "insert", "concat", "remove", "sort"} do
    H.ok(H.has_fn(table, name), "table." .. name)
  end
  H.eq(3, table.getn({1, 2, 3}))
  H.eq(7, table.maxn({[1] = 1, [3] = 3, [7] = 7}))
  local seen = {}
  table.foreach({a = 1, b = 2}, function(key, value) seen[key] = value end)
  H.eq(1, seen.a)
  H.eq(2, seen.b)
  local total = 0
  table.foreachi({10, 20, 30}, function(_, value) total = total + value end)
  H.eq(60, total)
end)

H.test("legacy: table.setn keeps the 5.1 obsolete error", function()
  -- 5.1 kept table.setn only to fail loudly; 5.2 deleted it. A program that
  -- probes for it or calls it sees exactly the 5.1 behaviour.
  H.err(function() return table.setn({}, 3) end, "'setn' is obsolete")
end)

H.test("legacy: string.gfind is the same function as string.gmatch", function()
  H.eq(string.gmatch, string.gfind, "5.1 registered one C function under both names")
  local words = {}
  for word in string.gfind("a b c", "%a+") do words[#words+1] = word end
  H.eq("a,b,c", table.concat(words, ","))
  H.ok(H.has_fn(string, "len"), "string.len")
  H.eq(3, string.len("abc"))
end)

H.test("legacy: 5.1 environment and module functions are still available", function()
  -- Removed by 5.2 in favour of lexical _ENV, which LuaJIT does not implement
  -- (ADR-002). These stay: they are how 5.1 code changes environments.
  H.ok(H.has_fn(_G, "setfenv"), "setfenv")
  H.ok(H.has_fn(_G, "getfenv"), "getfenv")
  H.ok(H.has_fn(_G, "loadstring"), "loadstring")
  H.ok(H.has_fn(_G, "unpack"), "unpack")
  H.ok(H.has_fn(_G, "newproxy"), "newproxy")
  H.ok(H.has_fn(_G, "module"), "module")
  H.ok(H.has_fn(debug, "getfenv"), "debug.getfenv")
  H.ok(H.has_fn(debug, "setfenv"), "debug.setfenv")
  local chunk = loadstring("return 42")
  H.eq(42, chunk())
  H.eq(1, unpack({1, 2, 3}))
end)

H.test("legacy: setfenv keeps working next to the 5.2 load-with-environment", function()
  local function reader() return value end
  local environment = {value = "from-environment"}
  setfenv(reader, environment)
  H.eq("from-environment", reader())
  -- The 5.2 spelling must coexist, not replace it.
  local chunk = load("return value", "chunk", "t", {value = "from-load"})
  H.eq("from-load", chunk())
end)

H.test("legacy: LuaJIT additions stay available next to the standard ones", function()
  -- bit and jit are LuaJIT extensions; table.new/table.clear and string.buffer
  -- are extensions of this fork. New stages must not shadow or remove them.
  H.ok(H.has_lib("bit"), "bit library")
  H.ok(H.has_lib("jit"), "jit library")
  -- table.new and string.buffer are preloaded submodules of this fork, not
  -- fields of the table/string tables.
  H.ok(type(require "table.new") == "function", "table.new")
  H.ok(type(require "table.clear") == "function", "table.clear")
  H.ok(type(require "table.clone") == "function", "table.clone")
  H.ok(type(require "table.nkeys") == "function", "table.nkeys")
  H.ok(type(require "table.isempty") == "function", "table.isempty")
  H.ok(type(require "table.isarray") == "function", "table.isarray")
  H.ok(type(require "string.buffer") == "table", "string.buffer")
  -- jit.prngstate é extensão do fork no namespace do jit (etapa 18); não é
  -- submódulo, é campo do módulo jit.
  H.ok(type(jit.prngstate) == "function", "jit.prngstate")
  H.eq(3, bit.band(7, 3))
end)

H.needs("searchers")

H.test("legacy: package.loaders and package.searchers are one table", function()
  -- 5.2 renamed the field; both names must resolve to the same table so that
  -- old code that patches loaders and new code that reads searchers agree.
  H.eq(package.loaders, package.searchers)
  H.ok(#package.loaders >= 4, "the four standard loaders are present")
end)

H.needs()
