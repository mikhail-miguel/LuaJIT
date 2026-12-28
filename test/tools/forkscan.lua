-- Fork inventory probe: answers, on the running binary, the questions that
-- docs/inventory/forks.md depends on.
--
--   ./src/luajit test/tools/forkscan.lua
--
-- The inventory classifies other LuaJIT forks by what they add on top of the
-- base commit b82d612. The lists of commits say what a fork *intends* to add;
-- only the running interpreter says what this tree actually does. Each check
-- below therefore observes the binary, never the source, and prints one line:
--
--   <id> <verdict> <detail>
--
-- Verdicts, in the vocabulary of docs/inventory/forks.md:
--
--   PRESENT        the fork's behaviour is already here (nothing to import)
--   ABSENT         the fork has something this tree does not have
--   INCONCLUSIVE   the probe cannot decide from Lua (needs CLI or C, see doc)
--
-- The script is a report, not a gate: it never fails, writes no file and
-- leaves the interpreter as it found it, so it can be run at any time and its
-- output pasted into the inventory. `make compat` does not run it.

local checks = {}

-- The repository root, so a C API check can read the header it lives in.
local script = (arg and arg[0] or ""):gsub("\\", "/")
local rootdir = script:match("^(.*)/test/tools/[^/]*$") or "."

-- C API additions cannot be called from Lua: this tree does not export the
-- symbols to `ffi.C` (they are not declared, and the binary is not linked with
-- -rdynamic). Reading src/lua.h answers the same question for the tree, and
-- the header is where the API contract lives anyway.
local function header_has(symbol)
  local f = io.open(rootdir .. "/src/lua.h", "r")
  if not f then return nil end
  local found = false
  for line in f:lines() do
    if line:find(symbol, 1, true) then found = true end
  end
  f:close()
  return found
end

--------------------------------------------------------------------------
-- Probe helpers
--------------------------------------------------------------------------

-- Compile a chunk in an environment that is thrown away afterwards, so a
-- check cannot leak globals into the next one.
local function compiles(code, env)
  local f = (loadstring or load)(code)
  if not f then return false end
  if env then setfenv(f, env) end
  return true
end

-- Run `code` as a chunk; return true plus all results, or false plus the error.
local function runs(code)
  local f = (loadstring or load)(code)
  if not f then return false, "compile error" end
  local res = { pcall(f) }
  if not res[1] then return false, tostring(res[2]) end
  return true, unpack(res, 2)
end

-- Build a closure with `n` real upvalues (not constants, so the parser keeps
-- them) and answer "did it compile?".
local function upvalues_compile(n)
  local parts, rets, args = {}, {}, {}
  for i = 1, n do
    parts[i] = "local a" .. i .. " = A[" .. i .. "]"
    rets[i] = "a" .. i
    args[i] = i
  end
  local src = "local A = ...; " .. table.concat(parts, " ") ..
              "; return function() return " .. table.concat(rets, "+") .. " end"
  local f = (loadstring or load)(src)
  if not f then return false end
  local ok, g = pcall(f, args)
  if not ok or type(g) ~= "function" then return false end
  -- The closure must actually carry n upvalues, otherwise the parser folded
  -- the locals away and the probe measures nothing.
  return debug.getinfo(g, "u").nups == n, g()
end

local function add(id, kind, question, fn, measure, symbol)
  checks[#checks + 1] = { id = id, kind = kind, question = question,
                          fn = fn, measure = measure, symbol = symbol }
end

--------------------------------------------------------------------------
-- A. Standard library and API surface that forks add
--------------------------------------------------------------------------

add("table-clone", "feature",
    "table.clone() (openresty/luajit2 617f1183)",
    function() return type(table.clone) == "function" end)

add("table-isempty", "feature",
    "table.isempty() (openresty/luajit2 b655c39a)",
    function() return type(table.isempty) == "function" end)

add("table-isarray", "feature",
    "table.isarray() (openresty/luajit2 5e4cf2be)",
    function() return type(table.isarray) == "function" end)

add("table-nkeys", "feature",
    "table.nkeys() (openresty/luajit2 0e646b54)",
    function() return type(table.nkeys) == "function" end)

-- The fork stores two extra user values directly on the thread object, so the
-- probe asks the thread itself, not a library entry.
add("thread-exdata", "feature",
    "thread.exdata field (openresty/luajit2 c844a613)",
    function()
      local co = coroutine.create(function() end)
      local ok = pcall(function() return co.exdata end)
      return ok
    end)

add("jit-prngstate", "feature",
    "jit.prngstate() (openresty/luajit2 8b510167)",
    function() return type(require("jit").prngstate) == "function" end)

-- The fork raises the limit on a closure's upvalues from 60 to 120. The probe
-- asks for the fork's behaviour (120 upvalues compile) and reports the limit
-- this tree imposes as detail.
add("upvalue-limit-120", "feature",
    "closure upvalue limit raised 60 -> 120 (openresty b6f2c457)",
    function() return upvalues_compile(120) end,
    function()
      if upvalues_compile(120) then return "limit >= 120" end
      if upvalues_compile(60) then return "limit is 60 (fork raises it to 120)" end
      return "limit below 60"
    end)

add("lua-resetthread", "capi",
    "lua_resetthread() C API (openresty/luajit2 dd18e26b)",
    nil, nil, "lua_resetthread")

add("lua-hashstring", "capi",
    "lua_hashstring() C API (tarantool/luajit b8587faf)",
    nil, nil, "lua_hashstring")

--------------------------------------------------------------------------
-- B. Behaviour that forks fix and this base must already have
--------------------------------------------------------------------------

-- LuaJIT issue #1532: math.floor()/ceil() with no argument used to return
-- stack garbage instead of raising; the message names the called function.
add("issue-1532-floor", "covered",
    "math.floor() with no argument raises (LuaJIT #1532)",
    function()
      local function stack() return 1.2 end
      local function call(f) stack(); return f() end
      local _, msg = pcall(call, math.floor)
      return type(msg) == "string" and
             msg:find("number expected, got no value", 1, true) ~= nil
    end)

add("issue-1532-ceil", "covered",
    "math.ceil() with no argument raises (LuaJIT #1532)",
    function()
      local function stack() return 1.2 end
      local function call(f) stack(); return f() end
      local _, msg = pcall(call, math.ceil)
      return type(msg) == "string" and
             msg:find("number expected, got no value", 1, true) ~= nil
    end)

add("ceil-minus-zero", "covered",
    "math.ceil(-0.9) keeps the -0 sign (tarantool 439a3a03)",
    function() return 1 / math.ceil(-0.9) == -math.huge end)

add("tonumber-nul", "covered",
    "tonumber('1\\0') is nil (tarantool gh-4773)",
    function() return tonumber("1\0") == nil and tonumber("1\0abc") == nil end)

add("string-arith-nul", "covered",
    "'1\\0' + 0 raises instead of converting (tarantool gh-4773)",
    function() return not pcall(function() return "1\0" + 0 end) end)

add("io-seek-string", "covered",
    "f:seek('set', '10') coerces the string (tarantool 7042f99c)",
    function()
      local name = os.tmpname()
      local f = assert(io.open(name, "w"))
      f:write("0123456789abcdef")
      f:close()
      f = assert(io.open(name, "r"))
      local ok, pos = pcall(f.seek, f, "set", "10")
      f:close()
      os.remove(name)
      return ok and pos == 10
    end)

-- Both spellings of the attribute have to parse, and `aligned` has to reach
-- the type: applied after the declarator it raises the alignment only (as GCC
-- does -- sizeof stays 1), applied before it pads the struct as well.
add("ffi-cdef-attribute", "covered",
    "ffi.cdef accepts __attribute__((aligned(16))) (openresty 2d339277)",
    function()
      local ffi = require "ffi"
      local ok1 = pcall(ffi.cdef,
        "typedef struct { char c; } fork_a16a __attribute__((aligned(16)));")
      local ok2 = pcall(ffi.cdef,
        "typedef struct { char c; } __attribute__((aligned(16))) fork_a16b;")
      return ok1 and ok2 and ffi.alignof("fork_a16a") == 16 and
             ffi.sizeof("fork_a16b") == 16
    end)

add("ffi-cdef-pragma", "covered",
    "ffi.cdef accepts #pragma pack(1) (openresty 2d339277)",
    function()
      local ffi = require "ffi"
      local ok = pcall(ffi.cdef, "#pragma pack(1)\ntypedef struct { char c; int i; } fork_packed_t;")
      return ok and ffi.sizeof("fork_packed_t") == 5
    end)

add("ffi-ptr-diff-64", "covered",
    "pointer difference beyond 32 bits (tarantool ab147784)",
    function()
      local ffi = require "ffi"
      local a = ffi.cast("int*", 2 ^ 40)
      local b = ffi.cast("int*", 4)
      return tonumber(a - b) == (2 ^ 40 - 4) / 4
    end)

--------------------------------------------------------------------------
-- C. Report
--------------------------------------------------------------------------

local counts = { PRESENT = 0, ABSENT = 0, INCONCLUSIVE = 0 }
local order = { "present", "absent", "inconclusive" }

for _, c in ipairs(checks) do
  local verdict, detail
  if c.kind == "capi" then
    local found = header_has(c.symbol)
    if found == nil then
      verdict, detail = "INCONCLUSIVE", "src/lua.h not readable"
    elseif found then
      verdict, detail = "PRESENT", "already in src/lua.h"
    else
      verdict, detail = "ABSENT", "fork has it, src/lua.h does not"
    end
  else
    local ok, res = pcall(c.fn)
    if not ok then
      verdict, detail = "INCONCLUSIVE", "probe error: " .. tostring(res)
    elseif res then
      verdict = "PRESENT"
      detail = c.kind == "feature" and "already here" or "already fixed here"
    else
      verdict = "ABSENT"
      detail = c.kind == "feature" and "fork has it, tree does not"
                               or "fork fixes it, tree does not"
    end
    if c.measure then
      local okm, extra = pcall(c.measure)
      if okm then detail = detail .. " [" .. tostring(extra) .. "]" end
    end
  end
  counts[verdict] = counts[verdict] + 1
  print(("%-20s %-12s %s"):format(c.id, verdict, detail))
  print(("%-20s %-12s %s"):format("", "", c.question))
end

print()
print(("checks: %d  present: %d  absent: %d  inconclusive: %d")
  :format(#checks, counts.PRESENT, counts.ABSENT, counts.INCONCLUSIVE))
print("see docs/inventory/forks.md for what each verdict means for the queue")
