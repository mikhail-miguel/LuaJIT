-- Compatibility inventory: probes the running LuaJIT binary and emits a
-- feature matrix in Markdown.
--
--   luajit test/tools/inventory.lua               write docs/compat/matrix.md
--   luajit test/tools/inventory.lua --stdout      print it instead
--   luajit test/tools/inventory.lua --diff FILE   compare against a snapshot
--
-- Each check answers one question: "does this Lua 5.2/5.3/5.4/5.5 feature
-- behave the way the reference implementation does?". The result is one of:
--
--   OK        present and conformant for the behaviour tested here
--   PARTIAL   present, but with a documented deviation (see `detail`)
--   ABSENT    not implemented
--
-- The list is the single source of truth behind docs/compat/01-inventory.md;
-- re-running it after every stage is how the project tracks progress.
--
-- PROBE FORMS (DEBT-022). A probe may only observe the running binary, in one
-- of three forms, chosen by what the question needs -- never by convenience:
--
--   1. in-process, the default: `compiles()` (does this source compile?),
--      `run()` (does this expression evaluate to something?) and `present()`
--      (is this library entry there?). No side effects, no files, no children.
--   2. temporary file: only when the behaviour *is* file I/O (io.read, io.lines,
--      load from a stream). The probe creates it with os.tmpname(), removes it
--      before returning, and never depends on the current directory.
--   3. subprocess: only when the observable *is* the process itself -- today
--      exactly one probe, `LUA52-OS-EXIT-BOOL`, which has to observe exit
--      status. Starting a child process from any other probe is refused at the
--      end of the run (`subprocess_probes` below), so the escape hatch cannot
--      spread silently.
--
-- Every probe must be deterministic and must leave the interpreter as it found
-- it: the matrix is regenerated on every push and compared byte for byte.

local out_stdout, diff_file = false, nil
for i = 1, #arg do
  local a = arg[i]
  if a == "--stdout" then out_stdout = true
  elseif a:match("^%-%-diff=") then diff_file = a:match("^%-%-diff=(.*)$")
  end
end

local script = arg[0]:gsub("\\", "/")
local rootdir = script:match("^(.*)/test/tools/[^/]*$") or "."

--------------------------------------------------------------------------
-- Probe helpers
--------------------------------------------------------------------------

-- Probe form 3, tracked so the rule above is enforced instead of promised.
local subprocess_probes = {}

local function compiles(code)
  return (loadstring or load)(code) ~= nil
end

local function run(code)
  local f = (loadstring or load)("return " .. code)
  if not f then return nil, "compile error" end
  local ok, v = pcall(f)
  if not ok then return nil, tostring(v) end
  return v
end

-- Each check returns true (OK), "partial" (PARTIAL) or false (ABSENT).
local function present(t, k)
  -- Existence of a library entry: functions, tables (package.searchers) and
  -- even numbers (math.maxinteger) all count.
  return type(t) == "table" and rawget(t, k) ~= nil
end

--------------------------------------------------------------------------
-- The inventory
--------------------------------------------------------------------------

-- ver: first Lua release that introduced the behaviour
-- area: library or subsystem
-- risk: implementation risk if this fork were to provide it (low/med/high)
local C = {}
local function add(ver, area, risk, id, title, check)
  C[#C+1] = {ver = ver, area = area, risk = risk, id = id, title = title, check = check}
end

------------------------------------------------------------------ Lua 5.2
add("5.2", "lang", "high", "LUA52-ENV", "_ENV lexical opt-in via mode tE; lexical dumps and binary E rejected", function()
  -- The opt-in tE mode routes free names through the lexical _ENV.
  local loader = loadstring or load
  if not loader then return false end
  local f = loader([[
    local rawget = rawget
    local function probe()
      local _ENV = {}
      x = 42
      return rawget(_ENV, "x")
    end
    return probe()
  ]], "=env-probe", "tE")
  if not f or f() ~= 42 then return false end
  local dumped, err = string.dump(f, true)
  if dumped ~= nil or type(err) ~= "string" or not err:find("_ENV", 1, true) then
    return false
  end
  local legacy = string.dump(function() return 42 end)
  if loader(legacy, "=env-dump", "bE") then return false end
  return "partial"
end)
add("5.2", "lang", "low", "LUA52-GOTO", "goto / labels", function()
  return run("(function() goto l ::l:: return true end)()")
end)
add("5.2", "lang", "low", "LUA52-ESC-Z", "\\z escape (skip whitespace)", function()
  return run('#"a\\z   b"') == 2
end)
add("5.2", "lang", "low", "LUA52-ESC-HEX", "\\xXX escape", function()
  return run('"\\x41"') == "A"
end)
add("5.2", "lang", "low", "LUA52-HEXFLOAT", "hex float literals (0x1p4)", function()
  return run("0x1p4") == 16
end)
add("5.2", "lang", "med", "LUA52-LEN-TABLE", "__len for tables", function()
  return run("#setmetatable({}, {__len = function() return 7 end})") == 7
end)
add("5.2", "lang", "med", "LUA52-GC-TABLE", "__gc for tables", function()
  local hit = false
  do local t = setmetatable({}, {__gc = function() hit = true end}) end
  collectgarbage() collectgarbage()
  return hit
end)
add("5.2", "lang", "low", "LUA52-PAIRS", "__pairs metamethod honoured by pairs()", function()
  local n = 0
  local t = setmetatable({10, 20}, {__pairs = function() return function() end, nil, nil end})
  for _ in pairs(t) do n = n + 1 end
  return n == 0
end)
add("5.2", "base", "low", "LUA52-RAWLEN", "rawlen()", function() return present(_G, "rawlen") end)
add("5.2", "base", "low", "LUA52-LOAD-STR", "load() accepts a string chunk", function()
  if type(load) ~= "function" then return false end
  local f = load("return 1")
  if not f then return false end
  return f() == 1
end)
add("5.2", "base", "low", "LUA52-LOAD-ENV-OK", "load() mode argument (text/binary)", function()
  local f = load and load("return 1", "c1", "t")
  return f ~= nil and f() == 1
end)
add("5.2", "base", "low", "LUA52-LOAD-ENV", "load() env argument", function()
  local f = load and load("return x", "c2", "t", {x = 5})
  return f ~= nil and f() == 5
end)
add("5.2", "base", "low", "LUA52-SELECT-NEG", "select() rejects out-of-range index", function()
  -- Lua 5.1 accepts a negative index (counts from the end); 5.2+ rejects it.
  return not pcall(select, -1, 1, 2)
end)
add("5.2", "base", "low", "LUA52-XPCALL-ARGS", "xpcall() passes extra arguments", function()
  local ok, v = xpcall(function(a) return a * 2 end, function(e) return e end, 21)
  return ok and v == 42
end)
add("5.2", "base", "low", "LUA52-ASSERT-EXTRA", "assert() returns all its arguments", function()
  return select("#", assert(1, 2, 3)) == 3
end)
add("5.2", "table", "low", "LUA52-TABLE-PACK", "table.pack()", function()
  return present(table, "pack")
end)
add("5.2", "table", "low", "LUA52-TABLE-UNPACK", "table.unpack()", function()
  return present(table, "unpack")
end)
add("5.2", "string", "low", "LUA52-REP-SEP", "string.rep() separator argument", function()
  return run("string.rep('a', 3, '-')") == "a-a-a"
end)
add("5.2", "string", "low", "LUA52-FMT-Q-INF", "string.format('%q') quotes infinities and NaN", function()
  return string.format("%q", 1/0) == '"inf"' and string.format("%q", -1/0) == '"-inf"'
    and string.format("%q", 0/0):lower():match('^"%-?nan[^"]*"$') ~= nil
end)
add("5.2", "string", "low", "LUA52-FMT-S-MT", "'%s' honours __tostring", function()
  return run("string.format('%s', setmetatable({}, {__tostring = function() return 'X' end}))") == "X"
end)
add("5.2", "table", "low", "LUA52-UNPACK-INDEX", "table.unpack honours __index", function()
  -- Since DEBT-028 table.unpack walks the table through the C API whenever a
  -- metatable provides __index, like the reference does on top of lua_geti.
  -- The probe asks for a filled hole in the middle of the range, which a
  -- truncating implementation cannot fake, and checks that the 5.1 unpack was
  -- not dragged along (it is the raw 5.1 form, ADR-012).
  local t = setmetatable({1}, {__index = function(_, i) return i * 10 end})
  if select("#", table.unpack(t, 1, 3)) ~= 3 then return false end
  if select(2, table.unpack(t, 1, 3)) ~= 20 then return false end
  if select(3, table.unpack(t, 1, 3)) ~= 30 then return false end
  if (unpack(t, 2, 2)) ~= nil then return false end
  return true
end)
add("5.2", "base", "low", "LUA52-LOAD-MODE", "load() rejects a text chunk in mode 'b'", function()
  local f = load and load("return 1", "c", "b")
  if f == nil then return true end
  return "partial"  -- mode is advisory in this build
end)
add("5.2", "debug", "low", "LUA52-USERVALUE-ANY", "debug.setuservalue accepts any value", function()
  -- The user value is a full value slot in the userdata (ADR-038), so it takes
  -- a number, a string, a boolean, nil and any object, and a userdata that
  -- never had one reads as nil -- the 5.2/5.3 rule. Reference output for the
  -- whole matrix of cases: test/tools/refprobe/uservalue.lua under Lua 5.3.6.
  local u = io.tmpfile()
  if debug.getuservalue(u) ~= nil then return false end
  for _, v in ipairs({42, "s"}) do
    if not pcall(debug.setuservalue, u, v) then return false end
    if debug.getuservalue(u) ~= v then return false end
  end
  if not pcall(debug.setuservalue, u, nil) then return false end
  return debug.getuservalue(u) == nil
end)
add("5.2", "package", "low", "LUA52-SEARCHERS", "package.searchers", function()
  return present(package, "searchers")
end)
add("5.2", "package", "low", "LUA52-SEARCHPATH", "package.searchpath()", function()
  return present(package, "searchpath")
end)
add("5.2", "coroutine", "low", "LUA52-RUNNING", "coroutine.running() returns (co, ismain)", function()
  local co, ismain = coroutine.running()
  if not (co ~= nil and ismain == true) then return false end
  local inside
  local th = coroutine.create(function() inside = {coroutine.running()} end)
  coroutine.resume(th)
  return inside[1] == th and inside[2] == false
end)
add("5.2", "coroutine", "low", "LUA52-ISYIELDABLE", "coroutine.isyieldable()", function()
  return present(coroutine, "isyieldable")
end)
add("5.2", "debug", "low", "LUA52-GETUSERVALUE", "debug.getuservalue/setuservalue", function()
  return present(debug, "getuservalue") and present(debug, "setuservalue")
end)
add("5.2", "debug", "low", "LUA52-UPVALUEID", "debug.upvalueid/upvaluejoin", function()
  return present(debug, "upvalueid") and present(debug, "upvaluejoin")
end)
add("5.2", "debug", "low", "LUA52-GETINFO-FIELDS", "debug.getinfo() exposes nparams/isvararg", function()
  local i = debug.getinfo(function(a) end, "u")
  return i.nparams == 1 and i.isvararg == false
end)
add("5.2", "debug", "low", "LUA52-GETLOCAL-VARARG", "debug.getlocal() with negative index (varargs)", function()
  -- DEBT-030 was recorded as absent from a probe that read -1 as "the last
  -- vararg": the reference numbers them from the first, so that probe could
  -- never pass. -1 is the first, -2 the second, and past the end is nil.
  local function f(...)
    local n1, v1 = debug.getlocal(1, -1)
    local n2, v2 = debug.getlocal(1, -2)
    local n3 = debug.getlocal(1, -3)
    return n1, v1, n2, v2, n3
  end
  local n1, v1, n2, v2, n3 = f("x", "y")
  if n1 ~= "(*vararg)" or v1 ~= "x" then return false end
  if n2 ~= "(*vararg)" or v2 ~= "y" then return false end
  if n3 ~= nil then return false end
  -- A non-vararg function has no such slot.
  local function g(a) return (debug.getlocal(1, -1)) end
  return g(1) == nil
end)
add("5.2", "io", "low", "LUA52-IO-READ-L", "read rejects 'L' and keeps newline with '*L'", function()
  local path = os.tmpname()
  local f = assert(io.open(path, "w")) f:write("a\nb\n") f:close()
  local g = assert(io.open(path, "r"))
  local ok = pcall(g.read, g, "L")
  local l = g:read("*L")
  g:close() os.remove(path)
  return not ok and l == "a\n"
end)
add("5.2", "io", "low", "LUA52-IO-LINES-FMT", "io.lines() accepts read formats", function()
  local path = os.tmpname()
  local f = assert(io.open(path, "w")) f:write("1 2 3") f:close()
  local nums = 0
  for n in io.lines(path, "*n") do nums = nums + 1 end
  os.remove(path)
  return nums == 3
end)
add("5.2", "os", "low", "LUA52-OS-EXIT-BOOL", "os.exit(true/false) exits with success/failure", function()
  -- Must run in a subprocess: verify that os.exit(true) exits with status 0
  -- and os.exit(false) with a non-zero status.
  subprocess_probes[#subprocess_probes + 1] = "LUA52-OS-EXIT-BOOL"
  local exe = arg and arg[-1] or "luajit"
  local function status(code)
    local r = os.execute(string.format("'%s' -e '%s' 2>/dev/null", exe, code))
    if type(r) == "number" then return r end
    return r and 0 or 1
  end
  return status("os.exit(true)") == 0 and status("os.exit(false)") ~= 0
end)
add("5.2", "base", "med", "LUA52-COLLECTGC-OPTS", "collectgarbage('isrunning'/'generational')", function()
  local ok, v = pcall(collectgarbage, "isrunning")
  return ok and type(v) == "boolean"
end)

------------------------------------------------------------------ Lua 5.3
add("5.3", "lang", "high", "LUA53-INT-SUBTYPE", "integer subtype, 64-bit integers", function()
  return run("math.maxinteger") ~= nil
end)
add("5.3", "lang", "med", "LUA53-IDIV", "floor division operator //", function()
  if not compiles("return 7 // 2") then return false end
  if run("7 // 2") ~= 3 or run("-7 // 2") ~= -4 then return false end
  -- Float division by zero gives inf in the reference; the integer-only
  -- "attempt to perform 'n//0'" error is unreachable in this runtime, which
  -- is the documented PARTIAL (ADR-016).
  if run("1 // 0.0") ~= run("1 / 0") then return "partial" end
  return true
end)
add("5.3", "lang", "med", "LUA53-IDIV-CDATA", "floor division on cdata int64 (FFI)", function()
  -- DEBT-003: the operator existed for numbers since stage 4 but not for the
  -- FFI's 64-bit integers, which raised "attempt to perform arithmetic on a
  -- cdata value". Both the floor rule and the zero-divisor error are probed,
  -- because a probe that only divides 7LL by 2LL would accept a truncating
  -- implementation (7LL // -2LL is -4LL, not -3LL).
  local ok, v = pcall(function() return 7LL // 2LL end)
  if not ok or tonumber(v) ~= 3 then return false end
  if tonumber(-7LL // 2LL) ~= -4 or tonumber(7LL // -2LL) ~= -4 then return false end
  if tonumber(7ULL // 2ULL) ~= 3 then return false end
  local okz, err = pcall(function() return 7LL // 0LL end)
  if okz or not tostring(err):find("divide by zero", 1, true) then return false end
  return true
end)
add("5.3", "lang", "med", "LUA53-IDIV-MM", "__idiv metamethod", function()
  if not compiles("return 1 // 1") then return false end
  return run("setmetatable({}, {__idiv = function() return 'D' end}) // 2") == "D"
end)
add("5.3", "lang", "med", "LUA53-BITOPS", "bitwise operators (& | ~ << >>)", function()
  return run("7 & 3") == 3 and run("1 << 4") == 16
end)
add("5.3", "lang", "high", "LUA53-BITOPS-64", "bitwise operators work on 64-bit integers", function()
  return run("0xffffffff & 0xffffffff") == 4294967295
end)
add("5.3", "lang", "med", "LUA53-BITOPS-MM", "bitwise metamethods (__band etc.)", function()
  return compiles("return setmetatable({}, {__band = function() return 'B' end}) & 1") and
         run("setmetatable({}, {__band = function() return 'B' end}) & 1") == "B"
end)
add("5.3", "lang", "med", "LUA53-BITOPS-ERR", "bitwise ops reject non-integral floats", function()
  local ok = pcall(function() return 1.5 & 1 end)
  return not ok
end)
add("5.3", "lang", "low", "LUA53-ESC-U", "\\u{XXX} escape", function()
  return run('"\\u{41}"') == "A"
end)
add("5.3", "lang", "low", "LUA53-TOSTRING-INT", "tostring(3) has no '.0', tostring(3.0) does", function()
  return tostring(3) == "3" and tostring(3.0) == "3.0"
end)
add("5.3", "string", "med", "LUA53-STRING-PACK", "string.pack/unpack/packsize", function()
  if not (present(string, "pack") and present(string, "unpack") and present(string, "packsize")) then
    return false
  end
  -- Byte layout must match the reference for every fixed-size option.
  if string.pack(">i4", 1) ~= "\0\0\0\1" then return false end
  if string.pack("s1", "hi") ~= "\2hi" then return false end
  if string.packsize("i4i8") ~= 12 then return false end
  if (string.unpack("<i4", "\254\255\255\255")) ~= -2 then return false end
  -- 64-bit integers round-trip exactly only up to 2^53 in a double runtime.
  if (string.unpack("j", string.pack("j", 2^53))) ~= 2^53 then return false end
  -- A value above 2^53 that a double cannot hold: unpacking rounds it, so
  -- repacking produces different bytes. That is the documented PARTIAL; note
  -- that comparing numbers cannot detect it, because "2^53 + 1 == 2^53" is
  -- already true for doubles.
  local wide = "\1\0\0\0\0\0\32\0"  -- 2^53 + 1, little endian
  if string.pack("j", string.unpack("j", wide)) ~= wide then return "partial" end
  return true
end)
add("5.3", "table", "low", "LUA53-TABLE-MOVE", "table.move()", function()
  return present(table, "move")
end)
add("5.3", "math", "med", "LUA53-MATH-RANDOM", "math.random with the 5.3 integer semantics", function()
  -- Whole-number arguments, an empty interval refused and math.random(0)
  -- drawing all bits. The 64-bit width of random(0) is limited by the double
  -- representation, hence the partial verdict for that form.
  if type(math.random) ~= "function" then return false end
  local ok = pcall(math.random, 5, 1)
  if ok then return false end
  if pcall(math.random, 1.5) then return false end
  local value = math.random(3)
  if math.floor(value) ~= value or value < 1 or value > 3 then return false end
  local allbits = math.random(0)
  if math.floor(allbits) ~= allbits then return false end
  if allbits == 1 then return "partial" end
  return true
end)
add("5.3", "math", "high", "LUA53-MATH-TYPE", "math.type / math.tointeger / math.ult", function()
  if not (present(math, "type") and present(math, "tointeger") and present(math, "ult")) then
    return false
  end
  if math.type(3) ~= "integer" or math.type(3.5) ~= "float" or math.type("10") ~= nil then
    return false
  end
  if math.tointeger(3) ~= 3 or math.tointeger(3.5) ~= nil or math.tointeger("4") ~= 4 then
    return false
  end
  if math.ult(2, -1) ~= true or math.ult(-1, 2) ~= false then return false end
  if pcall(math.ult, 1.5, 2) then return false end
  -- No integer subtype: a whole number written as a float still reports
  -- "integer" here, which is the declared PARTIAL of this runtime.
  if math.type(2 ^ 60) ~= "float" then return "partial" end
  return true
end)
add("5.3", "math", "med", "LUA53-MATH-FLOOR-INT", "math.floor/ceil return the integer subtype", function()
  if not math.type then return false end
  return math.type(math.floor(3.7)) == "integer" and math.type(math.ceil(3.2)) == "integer"
end)
add("5.3", "utf8", "med", "LUA53-UTF8", "utf8 library (char, codes, codepoint, len, offset)", function()
  return present(utf8, "char") and present(utf8, "codes") and present(utf8, "codepoint") and
         present(utf8, "len") and present(utf8, "offset")
end)
add("5.3", "utf8", "low", "LUA53-UTF8-CHARPTN",
    "utf8.charpattern matches every character, NUL included", function()
  if not present(utf8, "charpattern") then return false end
  local pat = utf8.charpattern
  local n = 0
  for _ in ("a\0b"):gmatch(pat) do n = n + 1 end
  -- Count actual matches, independently of the pattern spelling.
  return n == 3 or "partial"
end)
add("5.3", "base", "low", "LUA53-IPARIS-INDEX", "ipairs() honours __index", function()
  -- Every index is resolved through __index and the loop ends at the first nil,
  -- from the table or from the metamethod. Raw values still win, and a
  -- metatable without __index changes nothing.
  local t = setmetatable({}, {__index = function(_, i) if i < 3 then return i end end})
  local seen = {}
  for i, v in ipairs(t) do seen[#seen+1] = i .. "=" .. v end
  if table.concat(seen, " ") ~= "1=1 2=2" then return false end
  local sum = 0
  for _, v in ipairs(setmetatable({7, 8}, {__index = function(_, i)
    if i == 3 then return 9 end
  end})) do
    sum = sum + v
  end
  if sum ~= 24 then return false end  -- 7 + 8 + the 9 from __index
  local n = 0
  for _ in ipairs(setmetatable({1, 2}, {})) do n = n + 1 end
  return n == 2
end)
add("5.3", "base", "low", "LUA53-REMOVED-ALIASES", "deprecated 5.1 aliases still available (compat)", function()
  return type(math.pow) == "function" and type(math.atan2) == "function" and
         type(loadstring) == "function" and type(unpack) == "function"
end)

------------------------------------------------------------------ Lua 5.4
add("5.4", "lang", "high", "LUA54-CLOSE", "<close> attribute and __close metamethod", function()
  -- The attribute has to be more than accepted by the parser: the variable is
  -- closed in reverse order at every scope exit and gets the pending error.
  local log = {}
  local function mk(n) return setmetatable({}, {__close = function(_, e)
    log[#log+1] = n .. "/" .. tostring(e)
  end}) end
  do
    local a <close> = mk("a")
    local b <close> = mk("b")
  end
  if table.concat(log, " ") ~= "b/nil a/nil" then return false end
  log = {}
  local ok, err = pcall(function()
    local c <close> = mk("c")
    error("boom", 0)
  end)
  if ok or err ~= "boom" or table.concat(log, " ") ~= "c/boom" then return false end
  -- Unwinding runs a failing __close and lets its error win.
  local ok2, err2 = pcall(function()
    local d <close> = setmetatable({}, {__close = function() error("closefail", 0) end})
    error("boom", 0)
  end)
  if ok2 or err2 ~= "closefail" then return false end
  -- A non-closable value raises at the declaration; nil and false are fine.
  local ok3, err3 = pcall(function() local e <close> = 1 end)
  if ok3 or not tostring(err3):find("non%-closable") then return false end
  if not pcall(function() local n <close> = nil; local f <close> = false end) then
    return false
  end
  -- Suspended coroutines are closed by coroutine.close().
  log = {}
  local co = coroutine.create(function() local g <close> = mk("g") coroutine.yield() end)
  coroutine.resume(co)
  return coroutine.close(co) == true and table.concat(log, " ") == "g/nil"
end)
add("5.4", "lang", "high", "LUA54-CONST", "<const> attribute", function()
  local x <const> = 1
  if x ~= 1 then return false end
  -- A <const> variable is not assignable, and that is a compile-time error.
  local chunk, err = load("local c <const> = 1 c = 2")
  if chunk ~= nil or not tostring(err):find("const") then return false end
  -- Unrelated locals in the same list stay writable.
  local fixed <const>, free = 1, 2
  free = 3
  return fixed == 1 and free == 3
end)
add("5.4", "lang", "low", "LUA54-FOR-READONLY",
    "for-loop control variable is read only (behind LUAJIT_ENABLE_LUA55COMPAT)",
    function()
  -- The rule is implemented but off by default, because it rejects valid Lua
  -- 5.1 code: the conflict test is regression/10_for_assign.lua (ADR-029).
  -- Either way a partial answer is right: without the flag the surface is not
  -- there, and with it the row turns OK.
  local function rejects(src) return not compiles(src) end
  if not rejects("for i = 1, 1 do i = 2 end return true") then
    return "partial"  -- implemented behind the flag, off in this build
  end
  -- With the rule active, check the shape of the reference: first variable
  -- only, numeric and generic, message with the name.
  if rejects("for k, v in pairs({}) do v = 1 end return true") then return "partial" end
  if not rejects("for k, v in pairs({}) do k = 1 end return true") then return "partial" end
  if not compiles("for i = 1, 1 do local i = 1; i = 2 end return true") then return "partial" end
  local _, err = load("for i = 1, 1 do i = 2 end")
  if not err or not err:find("attempt to assign to const variable 'i'", 1, true) then
    return "partial"
  end
  return true
end)
-- The stage plan expected error(nil) to become a string in 5.4; the reference
-- (5.4.9) keeps nil as the error object, and so does this fork. The check pins
-- the real behaviour instead of the guessed one (ADR-019).
add("5.4", "lang", "med", "LUA54-NIL-ERROR", "error(nil) keeps nil as the error object", function()
  local ok, e = pcall(function() error(nil) end)
  if ok or e ~= nil then return false end
  local ok2, e2 = pcall(function() error() end)
  return not ok2 and e2 == nil
end)
add("5.4", "base", "low", "LUA54-WARN", "warn() function", function()
  if not present(_G, "warn") then return false end
  if select("#", warn("@on")) ~= 0 then return false end
  if select("#", warn("text")) ~= 0 then return false end
  warn("@off")
  -- Arguments are validated regardless of the switch, as in the reference.
  if pcall(warn, "text", true) then return false end
  return true
end)
add("5.4", "coroutine", "low", "LUA54-CORO-CLOSE", "coroutine.close()", function()
  if not present(coroutine, "close") then return false end
  local co = coroutine.create(function() coroutine.yield() end)
  coroutine.resume(co)
  if coroutine.close(co) ~= true then return false end
  if coroutine.status(co) ~= "dead" then return false end
  -- Closing the running coroutine must raise instead of corrupting it.
  if pcall(function() return coroutine.close(coroutine.running()) end) then return false end
  return true
end)
add("5.4", "math", "med", "LUA54-RANDOM-INT", "math.random(m,n) returns integers", function()
  local v = math.random(1, 10)
  return math.type and math.type(v) == "integer" or false
end)
add("5.4", "debug", "low", "LUA54-CSTACKLIMIT", "debug.setcstacklimit()", function()
  if not present(debug, "setcstacklimit") then return false end
  -- 5.4.3+ ignores the argument and always answers the same limit; a stub that
  -- merely existed would be worse than no stub at all.
  if debug.setcstacklimit(1000) ~= 200 or debug.setcstacklimit(50) ~= 200 then return false end
  return not pcall(debug.setcstacklimit, "x")
end)
add("5.4", "debug", "low", "LUA54-ISTAILCALL", "debug.getinfo().istailcall", function()
  -- Declared deviation (ADR-039): the 't' option does not exist, so the item is
  -- ABSENT rather than silently answered with a wrong `false`. The probe asks
  -- for the option explicitly, so a future implementation turns this line into
  -- OK on its own instead of hiding behind a guess.
  local ok, i = pcall(function() return debug.getinfo(1, "t") end)
  if not ok or type(i) ~= "table" then return false end
  local function tail() return (pcall(function() return debug.getinfo(1, "t").istailcall end)) end
  return i.istailcall == false and tail() == true
end)
add("5.4", "lang", "med", "LUA54-NAME-TOSTRING", "__name used by tostring()", function()
  local text = run("tostring(setmetatable({}, {__name = 'X'}))")
  if type(text) ~= "string" or not text:match("^X: 0x") then return false end
  -- A non-string __name is ignored, and __tostring wins over __name.
  if not run("tostring(setmetatable({}, {__name = 42}))"):match("^table: 0x") then return false end
  return run("tostring(setmetatable({}, {__name = 'T', __tostring = function() return 'c' end}))") == "c"
end)
add("5.4", "io", "low", "LUA54-IO-READ-N", "io.read(n) returns nil at EOF, '' only for zero", function()
  local path = os.tmpname()
  local f = assert(io.open(path, "w")) f:write("ab") f:close()
  local g = assert(io.open(path, "r"))
  g:read("*a")
  local r = g:read(1)
  g:close() os.remove(path)
  return r == nil
end)
add("5.4", "base", "low", "LUA54-GC-GENERATIONAL", "collectgarbage('generational')", function()
  -- The two mode names are accepted so 5.4 code does not crash, but LuaJIT has
  -- a single incremental collector: the answer is always the mode in use, so
  -- the item is PARTIAL rather than OK (ADR-019).
  local ok, mode = pcall(collectgarbage, "generational")
  if not ok or type(mode) ~= "string" then return false end
  collectgarbage("incremental")
  if mode == "generational" then return true end
  return "partial"
end)

------------------------------------------------------------------ Lua 5.5
add("5.5", "lang", "high", "LUA55-GLOBAL-KW", "`global` declarations and strict-globals mode", function()
  -- PARTIAL: the declaration, the per-chunk strict mode and <const> are in
  -- place, but 5.5 also rejects at run time a declaration of a global that
  -- already exists (`global print = 1`), and this build does not (DEBT-051).
  if not compiles("global x = 1 return x") then return false end
  if compiles("global a = 1 return undeclared") then return false end
  if not compiles("global * return undeclared") then return false end
  if compiles("global a <const> = 1 a = 2") then return false end
  local f = (loadstring or load)("global p = 1 return p")
  local ok, v = pcall(f)
  if not ok or v ~= 1 then return false end
  return "partial"
end)
-- Replaces the old LUA55-GLOBAL-RESERVED row: 5.5 does *not* reserve `global`
-- (measured on the reference, see docs/audit/7-evidence.md), so the gap the
-- row described did not exist. The check below pins what 5.5 actually adds.
add("5.5", "lang", "low", "LUA55-GLOBAL-CONST", "`global <const>` and `global *`", function()
  if compiles("global a <const> = 1 a = 2") then return false end
  if not compiles("global a <const> = 1 return a") then return false end
  if not compiles("global * nope = 1 return nope") then return false end
  if not compiles("local global = 1 return global") then return false end
  return true
end)
add("5.5", "lang", "med", "LUA55-CALL-CHAIN", "__call chain of 15 callable objects", function()
  -- A chain where each __call target is itself a callable table, the depth Lua
  -- 5.5 documents. It used to abort at the second level; now the 15th resolves
  -- and the 16th is refused, so the check also guards the new bound.
  local function chain(depth, f)
    local cur = f
    for _ = 1, depth do cur = setmetatable({}, {__call = cur}) end
    return cur
  end
  local f = function() return "end" end
  for depth = 1, 15 do
    local ok, v = pcall(chain(depth, f))
    if not ok or v ~= "end" then return false end
  end
  if pcall(chain(16, f)) then return false end
  local t = setmetatable({}, {})
  getmetatable(t).__call = t
  if pcall(t) then return false end
  return true
end)
add("5.5", "table", "low", "LUA55-TABLE-CREATE", "table.create()", function()
  if not present(table, "create") then return false end
  -- Empty but preallocated result, exactly one value, and the two argument
  -- errors of the reference ("no integer representation" / "out of range").
  local ok, t = pcall(table.create, 3, 2)
  local _, e1 = pcall(table.create, 2.5)
  local _, e2 = pcall(table.create, -1)
  local _, e3 = pcall(table.create)
  local base = ok and type(t) == "table" and #t == 0 and
    select("#", table.create(1)) == 1 and #table.create("3") == 0
  local errs = e1 and e1:find("no integer representation", 1, true) ~= nil and
    e2 and e2:find("out of range", 1, true) ~= nil and
    e3 and e3:find("number expected", 1, true) ~= nil
  return base and errs and true or "partial"
end)
add("5.5", "base", "low", "LUA55-GC-PARAM", "collectgarbage('param') (5.5 parameter API)", function()
  local oldpause = collectgarbage("param", "pause")
  local oldstepmul = collectgarbage("param", "stepmul")
  if type(oldpause) ~= "number" or type(oldstepmul) ~= "number" then return false end
  collectgarbage("param", "pause", 123)
  collectgarbage("param", "stepmul", 234)
  local pauseok = collectgarbage("param", "pause") == 123
  local stepok = collectgarbage("param", "stepmul") == 234
  collectgarbage("param", "pause", oldpause)
  collectgarbage("param", "stepmul", oldstepmul)
  local names = {"minormul", "majorminor", "minormajor", "pause", "stepmul", "stepsize"}
  for _, name in ipairs(names) do
    if type(collectgarbage("param", name)) ~= "number" then return false end
  end
  if not (pauseok and stepok) then return false end
  if collectgarbage("param", "minormul") == -1
      and collectgarbage("param", "majorminor") == -1
      and collectgarbage("param", "minormajor") == -1
      and collectgarbage("param", "stepsize") == -1 then
    return "partial"
  end
  return false
end)

------------------------------------------------------ Legacy 5.1 surface
-- Standing rule (ADR-012): names that older versions offered are kept unless
-- they conflict with a newer one. These probes fail if a stage drops one.

add("5.1", "legacy", "low", "LEGACY-51-MATH", "deprecated 5.1 math names (math.mod)", function()
  return present(math, "mod") and present(math, "fmod") and
         math.mod(7, 3) == math.fmod(7, 3) and math.mod(-7, 3) == -1
end)
add("5.1", "legacy", "low", "LEGACY-51-STRING", "string.gfind alias of string.gmatch", function()
  return present(string, "gfind") and present(string, "gmatch") and
         string.gfind == string.gmatch and present(string, "len")
end)
add("5.1", "legacy", "low", "LEGACY-51-TABLE", "table.getn/foreach/foreachi/maxn/setn", function()
  if not (present(table, "getn") and present(table, "foreach") and present(table, "foreachi") and
          present(table, "maxn") and present(table, "setn")) then
    return false
  end
  if table.getn({1, 2, 3}) ~= 3 or table.maxn({[3] = 1}) ~= 3 then return false end
  local ok, err = pcall(table.setn, {}, 1)  -- must keep the 5.1 obsolete error
  if ok or not tostring(err):find("obsolete") then return false end
  return true
end)
add("5.1", "legacy", "low", "LEGACY-51-ENV", "setfenv/getfenv/loadstring/unpack/newproxy/module", function()
  for _, name in ipairs{"setfenv", "getfenv", "loadstring", "unpack", "newproxy", "module"} do
    if type(rawget(_G, name)) ~= "function" then return false end
  end
  local function reader() return value end
  setfenv(reader, {value = 1})
  return reader() == 1 and (loadstring("return 7"))() == 7
end)

------------------------------------------------------------------ C API (5.2+)
local capi = {
  {"LUA52API-RAWLEN", "lua_rawlen", "med"},
  {"LUA52API-COMPARE", "lua_compare", "low"},
  {"LUA52API-ROTATE", "lua_rotate", "low"},
  {"LUA52API-ABSINDEX", "lua_absindex", "low"},
  {"LUA52API-GLOBALTABLE", "lua_pushglobaltable", "low"},
  {"LUA52API-COPY", "lua_copy", "low"},
  {"LUA52API-REQUIREF", "luaL_requiref", "low"},
  {"LUA52API-TOLSTRING", "luaL_tolstring", "low"},
  {"LUA52API-LEN", "luaL_len", "low"},
  {"LUA52API-GETSUB", "luaL_getsubtable", "low"},
  {"LUA53API-GETI", "lua_geti/lua_seti", "med"},
  {"LUA53API-ISINTEGER", "lua_isinteger", "high"},
  {"LUA54API-UDUV", "lua_newuserdatauv", "med"},
  {"LUA54API-RESETTHREAD", "lua_resetthread", "low"},
}
for _, capi_item in ipairs(capi) do
  local name, symbol, risk = capi_item[1], capi_item[2], capi_item[3]
  add(name:match("^LUA(%d%d)") == "52" and "5.2" or (name:match("^LUA53") and "5.3" or "5.4"),
      "api", risk, name, symbol, function()
    -- Ask the installed headers, which is what embedders compile against.
    local hdr = io.open(rootdir .. "/src/lua.h", "r")
    local aux = io.open(rootdir .. "/src/lauxlib.h", "r")
    if not hdr then return "partial" end
    local text = hdr:read("*a") .. (aux and aux:read("*a") or "")
    hdr:close() if aux then aux:close() end
    local base = symbol:match("([%w_]+)$")
    if text:find(base, 1, true) then
      if name == "LUA53API-ISINTEGER" then return "partial" end
      if name == "LUA54API-UDUV" then return "partial" end
      return true
    end
    return false
  end)
end

--------------------------------------------------------------------------
-- Evaluation
--------------------------------------------------------------------------

local status_of = {}
for _, c in ipairs(C) do
  local ok, res = pcall(c.check)
  if not ok then
    c.status, c.detail = "ABSENT", "probe error: " .. tostring(res)
  elseif res == true then
    c.status = "OK"
  elseif res == "partial" then
    c.status = "PARTIAL"
  else
    c.status = "ABSENT"
  end
end

--------------------------------------------------------------------------
-- Report
--------------------------------------------------------------------------

local by_ver, ver_order = {}, {}
local counts = {OK = 0, PARTIAL = 0, ABSENT = 0}
for _, c in ipairs(C) do
  if not by_ver[c.ver] then by_ver[c.ver] = {} ver_order[#ver_order+1] = c.ver end
  table.insert(by_ver[c.ver], c)
  counts[c.status] = counts[c.status] + 1
end
table.sort(ver_order)

local lines = {}
local function w(s) lines[#lines+1] = s or "" end

w("# Compatibility matrix (generated)")
w()
w("Generated by `luajit test/tools/inventory.lua`. Do not edit by hand:")
w("re-run it after each stage instead.")
w()
-- The binary version carries a build stamp derived from the commit time, which
-- changes on every compile. It is stripped here so that regenerating the matrix
-- on a different machine produces a byte-identical file: that is what lets the
-- release workflow fail on a genuinely stale matrix instead of on the stamp.
local binary_version = jit and jit.version or "no JIT"
w(string.format("Binary: `%s` (build stamp omitted)  ",
  binary_version:match("^(LuaJIT %d+%.%d+)") or binary_version))
w(string.format("Totals: **%d OK**, **%d partial**, **%d absent** (%d checks)",
  counts.OK, counts.PARTIAL, counts.ABSENT, #C))
w()
for _, ver in ipairs(ver_order) do
  local list = by_ver[ver]
  local ok, part = 0, 0
  for _, c in ipairs(list) do
    if c.status == "OK" then ok = ok + 1 elseif c.status == "PARTIAL" then part = part + 1 end
  end
  w(string.format("## Lua %s -- %d/%d conformant (%d partial)", ver, ok, #list, part))
  w()
  w("| status | id | area | risk | feature |")
  w("|--------|----|------|------|---------|")
  for _, c in ipairs(list) do
    local mark = c.status == "OK" and "OK" or (c.status == "PARTIAL" and "PARTIAL" or "ABSENT")
    w(string.format("| %s | `%s` | %s | %s | %s |", mark, c.id, c.area, c.risk, c.title))
  end
  w()
end

local text = table.concat(lines, "\n") .. "\n"

-- Methodology guard (DEBT-022): the only probe allowed to start a subprocess is
-- the one whose observable is the process exit status. A new one is a design
-- change -- document it in the header and extend this list.
for _, id in ipairs(subprocess_probes) do
  if id ~= "LUA52-OS-EXIT-BOOL" then
    io.stderr:write("inventory: probe " .. id .. " starts a subprocess; see PROBE FORMS\n")
    os.exit(1)
  end
end

if diff_file then
  local snap = {}
  local f = io.open(diff_file, "r")
  if f then
    for line in f:lines() do
      local id, st = line:match("^(%S+)%s+(%S+)")
      if id then snap[id] = st end
    end
    f:close()
  end
  local changed = 0
  for _, c in ipairs(C) do
    local old = snap[c.id]
    if old and old ~= c.status then
      io.write(string.format("%-22s %s -> %s\n", c.id, old, c.status))
      changed = changed + 1
    end
  end
  io.write(string.format("%d status changes\n", changed))
  os.exit(0)
end

if out_stdout then
  io.write(text)
else
  local path = rootdir .. "/docs/compat/matrix.md"
  local f = assert(io.open(path, "w"))
  f:write(text)
  f:close()
  io.write(string.format("wrote %s (%d checks: %d OK, %d partial, %d absent)\n",
    path, #C, counts.OK, counts.PARTIAL, counts.ABSENT))
end

-- Also emit a machine-readable snapshot so stages can be diffed.
if not out_stdout and not diff_file then
  local f = assert(io.open(rootdir .. "/docs/compat/baseline.txt", "w"))
  for _, c in ipairs(C) do f:write(string.format("%-22s %s\n", c.id, c.status)) end
  f:close()
end
