-- Diagnostic probes for the RISC-V 64 port (docs/compat/09-riscv64-port.md).
--
--   luajit test/tools/diag/riscv64.lua
--
-- Run by .github/workflows/diag.yml under qemu-riscv64 and published as an
-- annotation, so that an experiment on the port costs one dispatch instead of
-- one commit to the suite. Each line is self-contained; nothing here asserts,
-- it reports. When a line becomes an assertion it moves into the suite.

-- Sem buffer: uma sonda que derruba o processo tem de dizer onde parou.
io.stdout:setvbuf("no")

local ffi_ok, ffi = pcall(require, "ffi")

local function out(fmt, ...)
  print(string.format(fmt, ...))
end

out("version=%s arch=%s jit=%s", jit.version, jit.arch,
  tostring(jit.status()))
out("luajit=%s", _VERSION)

-- Number model: is the dual-number mode on, and are integers visible?
out("nummode: 1+1=%s type=%s; 2^31=%s type=%s; 2147483648==2^31 %s",
  tostring(1+1), type(1+1), tostring(2^31), type(2^31),
  tostring(2147483648 == 2^31))

--------------------------------------------------------------------------
-- ipairs with __index (cases/53_ipairs.lua fails in both modes)
--------------------------------------------------------------------------

local function ipairs_probe(label, t, n)
  local got = {}
  local it, state, var = ipairs(t)
  for _ = 1, n do
    local k, v = it(state, var)
    if k == nil then break end
    got[#got+1] = tostring(k) .. "=" .. tostring(v)
    var = k
  end
  out("ipairs[%s] -> %s", label, table.concat(got, " "))
end

local plain = {1, 20, 30}
ipairs_probe("plain array", plain, 5)

local with_fn = setmetatable({1}, {__index = function(_, k) return k * 10 end})
ipairs_probe("__index function", with_fn, 5)

local with_tab = setmetatable({1}, {__index = {[2] = "two", [3] = "three"}})
ipairs_probe("__index table", with_tab, 5)

-- The same lookup outside ipairs, to tell a broken __index from a broken
-- iterator: if this line is right and the ones above are not, the defect is in
-- the fast function, not in the metamethod machinery.
out("get[fn] t[2]=%s t[3]=%s", tostring(with_fn[2]), tostring(with_fn[3]))
out("get[table] t[2]=%s t[3]=%s", tostring(with_tab[2]), tostring(with_tab[3]))

--------------------------------------------------------------------------
-- <close> (cases/54_tbc.lua fails in both modes and one child dies)
--------------------------------------------------------------------------

local log = {}
local function closer(name)
  return setmetatable({}, {__close = function() log[#log+1] = name end})
end

local ok1, err1 = pcall(function()
  local a <close> = closer("a")
  local b <close> = closer("b")
  log[#log+1] = "body"
end)
out("close block: ok=%s err=%s log=%s", tostring(ok1), tostring(err1),
  table.concat(log, ","))

log = {}
local ok2, err2 = pcall(function()
  for i = 1, 2 do
    local c <close> = closer("iter" .. i)
    log[#log+1] = "i" .. i
  end
end)
out("close loop: ok=%s err=%s log=%s", tostring(ok2), tostring(err2),
  table.concat(log, ","))

log = {}
local ok3, err3 = pcall(function()
  local d <close> = closer("d")
  error("boom")
end)
out("close on error: ok=%s err=%s log=%s", tostring(ok3), tostring(err3),
  table.concat(log, ","))

-- A non-closable value must raise, one type at a time: the case file that
-- dies in the guest dies somewhere in here, and a segfault needs to know which
-- declaration killed it.
local function trial(label, src)
  local chunk = assert(loadstring(src))
  local ok, err = pcall(chunk)
  out("%s: ok=%s err=%s", label, tostring(ok), tostring(err))
end
trial("close on a number", "local x <close> = 1")
trial("close on a table", "local x <close> = {}")
trial("close on a table with a metatable", "local x <close> = setmetatable({}, {})")
trial("close on a string", "local x <close> = 'str'")
trial("close on a function", "local x <close> = function() end")
trial("close on a cdata", "local x <close> = require('ffi').new('int', 1)")
trial("close on nil", "local x <close> = nil")
trial("close on false", "local x <close> = false")

-- A non-closable value must raise.
local ok4, err4 = pcall(loadstring("local x <close> = 42"))
out("close on a number: ok=%s err=%s", tostring(ok4), tostring(err4))

--------------------------------------------------------------------------
-- math.floor/ceil in and out of a trace (cases/regression/13 fails with JIT on)
--
-- The recorder narrows floor()/ceil() to an integer where the VM fast function
-- does (LJ_FPRND_NARROW in src/lj_arch.h). The riscv64 fast function ends in
-- ->fff_resn and hands back a number, like arm64, so the knob has to say 0 --
-- otherwise 1/math.floor(-0.0) is -inf in the trace and +inf in the
-- interpreter. These probes print both paths for the same expression.
--------------------------------------------------------------------------

local inputs = {2.5, -2.5, 0.5, -0.5, 1.4999, -1.4999, 3, -3, -0.0, 0.0}
local function report(kind, f)
  local cold = {}
  for i = 1, #inputs do cold[i] = tostring(f(inputs[i])) end
  local hot = {}
  for _ = 1, 200 do
    for i = 1, #inputs do hot[i] = tostring(f(inputs[i])) end
  end
  out("%s cold=%s", kind, table.concat(cold, " "))
  out("%s hot =%s", kind, table.concat(hot, " "))
  for i = 1, #inputs do
    if cold[i] ~= hot[i] then
      out("%s MISMATCH input=%s cold=%s hot=%s", kind, tostring(inputs[i]),
        cold[i], hot[i])
    end
  end
  -- The sign of zero is what DEBT-054 was about: 1/(-0.0) is -inf.
  out("%s 1/floor(-0.0)=%s 1/ceil(-0.0)=%s", kind,
    tostring(1 / f(-0.0)), tostring(1 / f(-0.0)))
end
report("floor", math.floor)
report("ceil", math.ceil)

--------------------------------------------------------------------------
-- Floor division and the barrier I added to the VM (BC_IDIV*, BC_TBC)
--------------------------------------------------------------------------

out("idiv: 17//5=%s -17//5=%s 17//-5=%s 7.0//2=%s",
  tostring(17//5), tostring(-17//5), tostring(17//-5), tostring(7.0//2))
-- __len and pairs/ipairs with a metatable: the LJ_52META paths in the VM.
-- (The dual-number model of this fork has no math.mininteger, so int64 edge
-- cases for // go through the FFI, below.)
local lens = setmetatable({}, {__len = function() return 7 end})
out("__len with __len metamethod: %s (expected 7)", tostring(#lens))
local iplen = setmetatable({}, {__ipairs = function() return next, {}, nil end})
local seenpairs = 0
for _ in pairs(setmetatable({a = 1}, {__pairs = function(t)
  return function(_, k) if k == nil then return "synthetic", 1 end end, t, nil
end})) do seenpairs = seenpairs + 1 end
out("pairs with __pairs metamethod: %d iteration(s) (expected 1)", seenpairs)
out("ipairs(__ipairs table) type: %s", tostring(iplen))
local okd, errd = pcall(function() return 1//0 end)
out("idiv by zero: ok=%s err=%s", tostring(okd), tostring(errd))

if ffi_ok then
  local okc, errc = pcall(ffi.cdef, "int abs(int);")
  out("ffi: cdef=%s err=%s; abs(-5)=%s", tostring(okc), tostring(errc),
    tostring(okc and ffi.C.abs(-5)))
end

-- (sonda reenviada)

-- (mais um envio da sonda)
