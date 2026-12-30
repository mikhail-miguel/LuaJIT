-- Minimal, deterministic differential probes for the compatibility audit.
-- Usage: INTERPRETER test/tools/audit/freshness_probe.lua SCENARIO
-- The script deliberately uses only Lua 5.1-compatible surface syntax; newer
-- syntax is passed to load() as a string so the same file can be parsed by all
-- reference versions.
local scenario = arg[1] or "all"

local function hex(s)
  local out = {}
  for i = 1, #s do out[#out + 1] = string.format("%02x", string.byte(s, i)) end
  return table.concat(out)
end

local function render(v)
  local t = type(v)
  if t == "string" then
    local escaped = v:gsub("\\", "\\\\"):gsub("\"", "\\\""):gsub("\n", "\\n")
    return "s(\"" .. escaped .. "\")"
  elseif t == "number" then
    return "n(" .. string.format("%.17g", v) .. ")"
  elseif t == "nil" then
    return "nil"
  elseif t == "table" then
    return "table"
  else
    return t .. "(" .. tostring(v) .. ")"
  end
end

local AUDIT_MARK = "\0audit\0"

local function pack(...)
  return {n = select("#", ...), ...}
end

local function capture_normalized(f)
  local out = pack(pcall(f))
  if not out[1] then return "ERR:CALL" end
  local parts = {}
  for i = 2, out.n do parts[#parts + 1] = render(out[i]) end
  return table.concat(parts, ",")
end

local function capture(f)
  local out = pack(pcall(f))
  if not out[1] then return "ERR:" .. render(out[2]) end
  -- Helpers below return an already formatted audit result.  Mark it so the
  -- outer capture does not hex-encode that result a second time.
  if type(out[2]) == "string" and out[2]:sub(1, #AUDIT_MARK) == AUDIT_MARK then
    return out[2]:sub(#AUDIT_MARK + 1)
  end
  local parts = {}
  for i = 2, out.n do parts[#parts + 1] = render(out[i]) end
  return table.concat(parts, ",")
end

local function compile_status(src)
  local f = load(src, "=audit-probe")
  if not f then return "LOAD_ERR" end
  return "OK"
end

local function compile(src)
  return AUDIT_MARK .. compile_status(src)
end

local function compile_many(...)
  local out = {}
  for i = 1, select("#", ...) do out[#out + 1] = compile_status(select(i, ...)) end
  return AUDIT_MARK .. table.concat(out, " | ")
end

local function run_load_args(src, mode, env)
  local ok, result = pcall(function()
    local f = load(src, "=audit-probe", mode, env)
    if not f then return AUDIT_MARK .. "LOAD_ERR" end
    return AUDIT_MARK .. capture_normalized(f)
  end)
  if not ok then return "ERR:" .. render(result) end
  return result
end

local function run_load(src)
  local f = load(src, "=audit-probe")
  if not f then return AUDIT_MARK .. "LOAD_ERR" end
  local result = capture_normalized(f)
  if result == "" then result = "OK(no values)" end
  return AUDIT_MARK .. result
end

local function has(t, k)
  return type(t) == "table" and t[k] ~= nil
end

local function restore_gc_mode(previous)
  if type(previous) == "string" then
    pcall(collectgarbage, previous)
  else
    -- Lua 5.2 reports numeric mode-change results; its normal/incremental
    -- mode is the appropriate state to leave for the next probe.
    pcall(collectgarbage, "incremental")
  end
end

local function gc_call(option)
  local out = pack(pcall(collectgarbage, option))
  if not out[1] then out[2] = "ERROR" end
  return out
end

local function chain(depth, f)
  local cur = f
  for _ = 1, depth do cur = setmetatable({}, {__call = cur}) end
  return cur
end

local probes = {
  fmtq = function()
    return string.format("%q", 1/0), string.format("%q", -1/0), string.format("%q", 0/0)
  end,
  utf8pattern = function()
    if not has(utf8, "charpattern") then return "NO_LIBRARY" end
    return hex(utf8.charpattern)
  end,
  utf8_nul = function()
    if not has(utf8, "charpattern") then return "NO_LIBRARY" end
    local n = 0
    for _ in string.gmatch("a\0b", utf8.charpattern) do n = n + 1 end
    return n, utf8.len("a\0b")
  end,
  pack_i8 = function()
    if not has(string, "pack") then return "NO_LIBRARY" end
    return hex(string.pack("i8", 9007199254740993))
  end,
  mathtype = function()
    if not has(math, "type") then return "NO_LIBRARY" end
    return math.type(3.0), math.type(3), math.type(0/0)
  end,
  gcgen = function()
    -- Each mode change returns the previous mode in Lua 5.4/5.5.  Query the
    -- transitions in both directions so a returned value is not mistaken for
    -- the mode after the call.
    local a = gc_call("incremental")
    local b = gc_call("generational")
    local c = gc_call("incremental")
    if a[1] then restore_gc_mode(a[2]) end
    return a.n, a[1], a[2], b.n, b[1], b[2], c.n, c[1], c[2]
  end,
  forreadonly = function()
    return compile("for i = 1, 1 do i = 2 end")
  end,
  globalkw = function()
    local result = run_load("global audit_probe = 1; return audit_probe")
    pcall(function() audit_probe = nil end)
    return result
  end,
  globalkw_existing = function()
    audit_probe_existing = 0
    local result = run_load("global audit_probe_existing = 1; return audit_probe_existing")
    audit_probe_existing = nil
    return result
  end,
  callchain = function()
    local function at_depth(depth)
      local ok, result = pcall(function()
        return chain(depth, function() return "end" end)()
      end)
      if not ok then
        local message = tostring(result)
        if message:find("__call", 1, true) and message:find("chain too long", 1, true) then
          return "ERR:CHAIN_LIMIT"
        end
        return "ERR:CALL"
      end
      return "OK:" .. render(result)
    end
    return AUDIT_MARK .. at_depth(15) .. " | " .. at_depth(16)
  end,
  callchain_args = function()
    local f = function(...) return select("#", ...), ... end
    local a = capture_normalized(function() return chain(1, f)("x") end)
    local b = capture_normalized(function() return chain(2, f)("x") end)
    return AUDIT_MARK .. (a == "" and "OK(no values)" or a) .. " | " ..
      (b == "" and "OK(no values)" or b)
  end,
  idivzero = function()
    return run_load("return 1 // 0.0")
  end,
  idiv = function()
    return run_load("return 7 // 2, -7 // 2")
  end,
  gctable = function()
    local hit = false
    do
      local t = setmetatable({}, {__gc = function() hit = true end})
    end
    collectgarbage()
    collectgarbage()
    return hit
  end,
  env = function()
    return run_load("local _ENV = {x = 42}; return x")
  end,
  env_mode = function()
    return run_load_args("local _ENV = {x = 42}; return x", "tE", nil)
  end,
  pairs = function()
    local t = setmetatable({10, 20}, {__pairs = function()
      return function() return nil end
    end})
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
  end,
  ipairs_index = function()
    local t = setmetatable({}, {__index = function(_, k)
      if k == 1 then return 42 end
    end})
    local iter, state, control = ipairs(t)
    local a, b = iter(state, control)
    return a, b
  end,
  unpack_index = function()
    local t = setmetatable({}, {__index = function(_, k) return k * 10 end})
    local u = table.unpack or unpack
    return u(t, 1, 2)
  end,
  unpack_default_index = function()
    local t = setmetatable({}, {__index = function(_, k) return k * 10 end})
    local u = table.unpack or unpack
    local r = pack(u(t))
    return r.n, r[1], r[2]
  end,
  unpack_default_len = function()
    local t = setmetatable({}, {
      __len = function() return 2 end,
      __index = function(_, k) return k * 10 end
    })
    local u = table.unpack or unpack
    local r = pack(u(t))
    return r.n, r[1], r[2]
  end,
  len = function()
    return #setmetatable({}, {__len = function() return 7 end})
  end,
  nilerror = function()
    local ok, e = pcall(function() error(nil) end)
    return ok, e
  end,
  coroclose = function()
    if not has(coroutine, "close") then return "NO_LIBRARY" end
    local co = coroutine.create(function() coroutine.yield() end)
    coroutine.resume(co)
    local a, b = coroutine.close(co)
    return a, b, coroutine.status(co)
  end,
  cstacklimit = function()
    if not has(debug, "setcstacklimit") then return "NO_LIBRARY" end
    return debug.setcstacklimit(1000), debug.setcstacklimit(50)
  end,
  random = function()
    local v = math.random(1, 10)
    local subtype = has(math, "type") and math.type(v) or "NO_MATH_TYPE"
    return subtype, v >= 1 and v <= 10 and v == math.floor(v)
  end,
  table_create = function()
    if not has(table, "create") then return "NO_LIBRARY" end
    local t = table.create(3, 2)
    return #t, select("#", table.create(1))
  end,
  rawlen = function()
    if not has(_G, "rawlen") then return "NO_LIBRARY" end
    return rawlen({1, 2, 3})
  end,
  load_env = function()
    return run_load_args("return x", "t", {x = 5})
  end,
  xpcall_args = function()
    return xpcall(function(a) return a * 2 end, function(e) return e end, 21)
  end,
  assert_extra = function()
    return select("#", assert(1, 2, 3))
  end,
  table_pack = function()
    if not has(table, "pack") then return "NO_LIBRARY" end
    local t = table.pack("a", nil, "c")
    return t.n, t[1], t[2], t[3]
  end,
  string_rep = function()
    return string.rep("a", 3, "-")
  end,
  fmt_s_mt = function()
    return string.format("%s", setmetatable({}, {__tostring = function() return "X" end}))
  end,
  coroutine_running = function()
    local co, main = coroutine.running()
    return co ~= nil, main
  end,
  isyieldable = function()
    if not has(coroutine, "isyieldable") then return "NO_LIBRARY" end
    return coroutine.isyieldable()
  end,
  io_read_n = function()
    local path = os.tmpname()
    local f = assert(io.open(path, "w"))
    f:write("ab")
    f:close()
    local g = assert(io.open(path, "r"))
    g:read("*a")
    local r = g:read(1)
    g:close()
    os.remove(path)
    return r == nil, r == ""
  end,

}

local matrix_probes = {
  -- The matrix IDs below deliberately reuse the same small observable for
  -- every interpreter.  New syntax is always inside a string passed to load.
  ["LUA52-ENV"] = function()
    return run_load_args("local _ENV = {x = 42}; return x", "tE", nil)
  end,
  ["LUA52-GOTO"] = function()
    return run_load("return (function() goto l ::l:: return true end)()")
  end,
  ["LUA52-ESC-Z"] = function()
    return run_load([=[return #"a\z   b"]=])
  end,
  ["LUA52-ESC-HEX"] = function()
    return run_load([=[return "\x41"]=])
  end,
  ["LUA52-HEXFLOAT"] = function()
    return run_load("return 0x1p4")
  end,
  ["LUA52-LEN-TABLE"] = probes.len,
  ["LUA52-GC-TABLE"] = probes.gctable,
  ["LUA52-PAIRS"] = probes.pairs,
  ["LUA52-RAWLEN"] = probes.rawlen,
  ["LUA52-LOAD-STR"] = function() return run_load("return 1") end,
  ["LUA52-LOAD-ENV-OK"] = function() return run_load_args("return 1", "t", nil) end,
  ["LUA52-LOAD-ENV"] = probes.load_env,
  ["LUA52-XPCALL-ARGS"] = probes.xpcall_args,
  ["LUA52-ASSERT-EXTRA"] = probes.assert_extra,
  ["LUA52-TABLE-PACK"] = probes.table_pack,
  ["LUA52-TABLE-UNPACK"] = function()
    if not has(table, "unpack") then return "NO_LIBRARY" end
    local r = pack(table.unpack({1, 2, 3}))
    return r.n, r[1], r[2], r[3]
  end,
  ["LUA52-REP-SEP"] = probes.string_rep,
  ["LUA52-FMT-Q-INF"] = probes.fmtq,
  ["LUA52-FMT-S-MT"] = probes.fmt_s_mt,
  ["LUA52-UNPACK-INDEX"] = probes.unpack_index,
  ["LUA52-LOAD-MODE"] = function()
    local f, e = load("return 1", "=audit-probe", "b")
    return f == nil, type(e) == "string"
  end,
  ["LUA52-USERVALUE-ANY"] = function()
    if not has(debug, "setuservalue") then return "NO_LIBRARY" end
    local u = io.tmpfile()
    if not u then return "NO_FILE" end
    local a = pack(pcall(debug.setuservalue, u, 42))
    local b = pack(pcall(debug.setuservalue, u, "s"))
    local c = pack(pcall(debug.setuservalue, u, nil))
    local d = pack(debug.getuservalue(u))
    u:close()
    return a.n, a[1], b.n, b[1], c.n, c[1], d.n, d[1]
  end,
  ["LUA52-SEARCHERS"] = function() return has(package, "searchers") end,
  ["LUA52-SEARCHPATH"] = function() return has(package, "searchpath") end,
  ["LUA52-RUNNING"] = probes.coroutine_running,
  ["LUA52-ISYIELDABLE"] = probes.isyieldable,
  ["LUA52-GETUSERVALUE"] = function()
    return has(debug, "getuservalue"), has(debug, "setuservalue")
  end,
  ["LUA52-UPVALUEID"] = function()
    if not has(debug, "upvalueid") then return "NO_LIBRARY" end
    local x = 1
    local function f() return x end
    return debug.upvalueid(f, 1) ~= nil, has(debug, "upvaluejoin")
  end,
  ["LUA52-GETINFO-FIELDS"] = function()
    local i = debug.getinfo(function(a) end, "u")
    return i.nparams, i.isvararg
  end,
  ["LUA52-GETLOCAL-VARARG"] = function()
    local function f(...)
      local n1, v1 = debug.getlocal(1, -1)
      local n2, v2 = debug.getlocal(1, -2)
      local n3 = debug.getlocal(1, -3)
      return n1, v1, n2, v2, n3
    end
    return f("x", "y")
  end,
  ["LUA52-IO-READ-L"] = function()
    local path = os.tmpname()
    local f = assert(io.open(path, "w"))
    f:write("a\nb\n")
    f:close()
    local g = assert(io.open(path, "r"))
    local ok, value = pcall(g.read, g, "L")
    g:close()
    os.remove(path)
    if not ok then return "ERR" end
    return hex(value)
  end,
  ["LUA52-IO-LINES-FMT"] = function()
    local path = os.tmpname()
    local f = assert(io.open(path, "w"))
    f:write("1 2 3")
    f:close()
    local n = 0
    local ok, err = pcall(function()
      for _ in io.lines(path, "*n") do n = n + 1 end
    end)
    os.remove(path)
    if not ok then return "ERR:" .. render(err) end
    return n
  end,
  ["LUA52-OS-EXIT-BOOL"] = function()
    local exe = arg and arg[-1] or "luajit"
    local function status(code)
      local r = os.execute(string.format("'%s' -e '%s' >/dev/null 2>&1", exe, code))
      if type(r) == "number" then return r end
      return r and 0 or 1
    end
    return status("os.exit(true)") == 0, status("os.exit(false)") ~= 0
  end,
  ["LUA52-COLLECTGC-OPTS"] = function()
    local a = gc_call("isrunning")
    local b = gc_call("generational")
    if b[1] then restore_gc_mode(b[2]) end
    return a.n, a[1], a[2], b.n, b[1], type(b[2]), b[2]
  end,

  ["LUA53-IDIV"] = probes.idiv,
  ["LUA53-IDIV-CDATA"] = function()
    local ok = pcall(require, "ffi")
    if not ok then return "NO_FFI" end
    return run_load("return 7LL // 2LL")
  end,
  ["LUA53-IDIV-MM"] = function()
    return run_load("return setmetatable({}, {__idiv = function() return 'D' end}) // 2")
  end,
  ["LUA53-BITOPS"] = function()
    return run_load("return 5 & 3, 5 | 2, ~0, 1 << 3, 8 >> 1")
  end,
  ["LUA53-ESC-U"] = function()
    return run_load([=[return "\u{41}"]=])
  end,
  ["LUA53-STRING-PACK"] = function()
    if not has(string, "pack") then return "NO_LIBRARY" end
    local p = string.pack("i8", 9007199254740993)
    local u, nextpos = string.unpack("i8", p)
    return hex(p), string.packsize("i8"), u, nextpos
  end,
  ["LUA53-TABLE-MOVE"] = function()
    if not has(table, "move") then return "NO_LIBRARY" end
    local t = {1, 2, 3}
    table.move(t, 1, 3, 4)
    return t[4], t[5], t[6]
  end,
  ["LUA53-MATH-RANDOM"] = probes.random,
  ["LUA53-MATH-TYPE"] = probes.mathtype,
  ["LUA53-MATH-FLOOR-INT"] = function()
    if not has(math, "type") then return "NO_LIBRARY" end
    return math.type(math.floor(3.0)), math.type(math.ceil(3.0))
  end,
  ["LUA53-UTF8"] = function()
    if not has(utf8, "char") then return "NO_LIBRARY" end
    local o = pack(utf8.offset("a\0b", 2))
    return hex(utf8.char(65, 128)), utf8.len("a\0b"), utf8.codepoint("A"), o.n, o[1], o[2]
  end,
  ["LUA53-UTF8-CHARPTN"] = probes.utf8_nul,
  ["LUA53-IPARIS-INDEX"] = probes.ipairs_index,
  ["LUA53-REMOVED-ALIASES"] = function()
    return type(math.pow), type(math.atan2), type(loadstring), type(unpack)
  end,

  ["LUA54-CLOSE"] = function()
    return run_load([=[
      local log = {}
      local function mk(x) return setmetatable({}, {__close = function() log[#log + 1] = x end}) end
      do local a <close> = mk("a") end
      return table.concat(log, ",")
    ]=])
  end,
  ["LUA54-CONST"] = function()
    return compile_many("local x <const> = 1; return x", "local x <const> = 1; x = 2")
  end,
  ["LUA54-FOR-READONLY"] = probes.forreadonly,
  ["LUA54-NIL-ERROR"] = probes.nilerror,
  ["LUA54-WARN"] = function()
    if not has(_G, "warn") then return "NO_LIBRARY" end
    local a = pack(pcall(warn, "@off"))
    local b = pack(pcall(warn, "text", "@on"))
    pcall(warn, "@on")
    return a.n, a[1], b.n, b[1], b[2] == nil
  end,
  ["LUA54-CORO-CLOSE"] = probes.coroclose,
  ["LUA54-RANDOM-INT"] = probes.random,
  ["LUA54-CSTACKLIMIT"] = function()
    if not has(debug, "setcstacklimit") then return "NO_LIBRARY" end
    return probes.cstacklimit()
  end,
  ["LUA54-NAME-TOSTRING"] = function()
    local a = tostring(setmetatable({}, {__name = "X"}))
    local b = tostring(setmetatable({}, {__name = "T", __tostring = function() return "c" end}))
    return a:match("^X:") ~= nil, b == "c"
  end,
  ["LUA54-IO-READ-N"] = probes.io_read_n,
  ["LUA54-GC-GENERATIONAL"] = probes.gcgen,

  ["LUA55-GLOBAL-KW"] = probes.globalkw,
  ["LUA55-GLOBAL-KW-EXISTING"] = probes.globalkw_existing,
  ["LUA55-GLOBAL-CONST"] = function()
    return compile_many(
      "global a <const> = 1; return a",
      "global a <const> = 1; a = 2",
      "global *; nope = 1; return nope",
      "local global = 1; return global"
    )
  end,
  ["LUA55-CALL-CHAIN"] = probes.callchain,
  ["LUA55-CALL-CHAIN-ARGS"] = probes.callchain_args,
  ["LUA55-UTF8-OFFSET"] = function()
    if not has(utf8, "offset") then return "NO_LIBRARY" end
    local r = pack(utf8.offset("a\0b", 2))
    return r.n, r[1], r[2]
  end,
  ["LUA55-TABLE-CREATE"] = probes.table_create,
}

for name, probe in pairs(matrix_probes) do probes[name] = probe end

if scenario == "all" then
  local names = {}
  for name in pairs(probes) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    print(name .. "=" .. capture(probes[name]))
  end
else
  local probe = probes[scenario]
  if not probe then error("unknown scenario: " .. tostring(scenario)) end
  print(scenario .. "=" .. capture(probe))
end
