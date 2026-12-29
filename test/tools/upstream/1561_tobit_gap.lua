-- Upstream issue #1561, "TOBIT narrowing skips constants outside the int32
-- range since f80b349".
--
-- Since f80b349 (#1411) a constant is narrowed in TOBIT mode only if it fits an
-- int32, so `bit.tobit(a + 0xd76aa478)` loses the integer ADD path: the trace
-- carries `CONV` + `num ADD` + `TOBIT` where a plain integer `ADD` was used
-- before. That is a **performance** report, not a wrong result.
--
-- WHY THERE IS AN ORACLE NOW
--   Until 2026-12-29 this probe only printed two timings and the verdict SKIP,
--   because DEBT-060 said the missing piece was an oracle for the *shape* of the
--   IR ("o traço contém `num ADD` + `TOBIT` onde antes havia um `ADD` inteiro").
--   Timings cannot be that oracle: they do not travel to an emulated target,
--   they do not distinguish "the narrowing is gone" from "the machine is slow",
--   and on qemu they are noise. The IR is the same on every architecture, so the
--   oracle below is the same on every architecture.
--
-- HOW THE IR IS READ
--   `jit.util.traceir` in this tree returns `m, ot, op1, op2, prev` (see
--   src/lib_jit.c): `ot` packs the opcode in the high bits and the type in the
--   low byte, and `op1`/`op2` are refs into the same trace when the operand mode
--   is a ref (negative values are constants). The opcode names come from
--   `jit.vmdef.irnames`, a string of fixed-width six-character fields, exactly
--   like `bcnames`. `jit.util.irnames` does not exist here, which is why the
--   table is parsed from `jit.vmdef`.
--
-- WHAT THE VERDICT MEANS
--   PASS  the reported cost is visible in the shape: the big-constant case pays
--         **more** conversions than the control case (0x576aa478, which fits
--         int32). It is **accepted**: DEBT-060 closed on 2026-12-29 as a
--         declared deviation (ADR-056), because the test that restores the fast
--         path truncates out-of-int32 constants to 32 bits. A PASS therefore
--         means "the cost is here, as accepted", not "something broke".
--   SKIP  this target shows the same shape for both constants -- on x86-64 that
--         is what the probe measures, and it matches the 1.1x timing ratio of
--         the catalogue against the 3.2x-11x of arm64/ppc. The cost is a cost,
--         not a different shape, on this target, and a probe that called that a
--         pass or a failure would be lying in one direction or the other.
--         Measured on 2026-12-29 with the pre-f80b349 test forced back into
--         lj_opt_narrow.c on a scratch build: the big case went from 39 to 40
--         instructions (the same as the control), the ratio fell from 1.2x to
--         1.0x, the CONV count did not move in either direction and the result
--         stayed -57032416. That is the counterproof: the shape is **not** what
--         separates the two states on x86-64, so the rule stays the CONV count
--         and the debt's closing condition has to be measured where the gap is
--         (arm64, ppc), not here.
--   FAIL  the oracle could not see the control case (no TOBIT in its trace).
--         That is a broken measurement, not a defect of the compiler, so it is
--         the only verdict that returns a failure.
--
--   This is a workbench probe (`make upstream`, non-blocking in CI), so a FAIL
--   here publishes the state without stopping the run.

local ok_util, ju = pcall(require, "jit.util")
local ok_vmd, vmd = pcall(require, "jit.vmdef")
if not ok_vmd then
  -- The runner (`test/tools/upstream/run.sh`) does not set LUA_PATH, and the
  -- generated file lives in the tree: `src/jit/vmdef.lua` is the same table that
  -- `require("jit.vmdef")` would load from an installed share directory.
  local f = loadfile("src/jit/vmdef.lua")
  if f then ok_vmd, vmd = pcall(f) end
end
if not (ok_util and ok_vmd and ju.traceir and vmd.irnames) then
  local falta = {}
  if not ok_util then falta[#falta + 1] = "jit.util"
  elseif not ju.traceir then falta[#falta + 1] = "jit.util.traceir" end
  if not ok_vmd then falta[#falta + 1] = "jit.vmdef" end
  if ok_vmd and not vmd.irnames then falta[#falta + 1] = "jit.vmdef.irnames" end
  print("verdict: SKIP  sem " .. table.concat(falta, " nem ") ..
        " nesta construção (a sonda não pode ler o IR)")
  return
end
if not jit.status() then
  print("verdict: SKIP  JIT desligado nesta construção (alvo sem JIT ou -joff)")
  return
end

local NAMES = {}
do
  local s = vmd.irnames
  for i = 0, #s / 6 - 1 do
    NAMES[i] = (s:sub(i * 6 + 1, i * 6 + 6):gsub("%s+$", ""))
  end
end

local tobit, band = bit.tobit, bit.band
local t = {}
for i = 1, 16 do t[i] = i end

local function small(n)  -- 0x576aa478: cabe em int32
  local a = 0
  for i = 1, n do a = tobit(a + t[band(i, 15) + 1] + 0x576aa478) end
  return a
end

local function big(n)    -- 0xd76aa478: fora de int32
  local a = 0
  for i = 1, n do a = tobit(a + t[band(i, 15) + 1] + 0xd76aa478) end
  return a
end

-- Capture the trace of each function -----------------------------------------
local captured = {}
jit.attach(function(what, tr, func)
  if what ~= "stop" or (func ~= small and func ~= big) then return end
  local ops, n = {}, 0
  while true do
    local m, ot, op1, op2 = ju.traceir(tr, n)
    if not ot then break end
    ops[n] = { name = NAMES[math.floor(ot / 256)] or ("op" .. math.floor(ot / 256)),
               op1 = op1, op2 = op2 }
    n = n + 1
  end
  captured[func] = { tr = tr, ops = ops, n = n }
end, "trace")

jit.opt.start("hotloop=1", "hotexit=1")
small(50)
big(50)
jit.attach(function() end)  -- desanexa: daqui para baixo nada mais é capturado

-- Classify: how the two constants compile, as counts of the two instructions
-- the report is about ---------------------------------------------------------
--   "one CONV per iteration where an integer ADD was" is the cost, and the two
--   instructions that carry it are CONV and TOBIT. So the measurement is the
--   pair (CONV count, TOBIT count) for each case:
--
--     * if the big case carries more of either than the control, the cost is
--       visible in the shape on this target (PASS);
--     * if both carry the same, it is not visible here -- measured on x86-64,
--       where the shapes coincide (1 CONV each, 40 x 39 instructions) and the
--       timing ratio is 1.1x, against 3.2x-11x on arm64/ppc (SKIP);
--     * FAIL only when there is no trace at all to read, which is a broken
--       measurement and not a defect of the compiler.
--
--   The counts travel **inside the verdict line** on purpose: the CI step copies
--   only the lines the runner prints into the annotations, so a number that is
--   not in that line never reaches the reader.
local function signature(c)
  local convs, tobits = 0, 0
  if not c then return nil end
  for i = 0, c.n - 1 do
    local o = c.ops[i]
    if o.name == "CONV" then convs = convs + 1 end
    if o.name == "TOBIT" then tobits = tobits + 1 end
  end
  return { convs = convs, tobits = tobits, n = c.n }
end

local small_k = signature(captured[small])
local big_k = signature(captured[big])

local function describe(name, k)
  if not k then return name .. " sem traço" end
  return ("%s %d CONV/%d TOBIT/%d ins"):format(name, k.convs, k.tobits, k.n)
end
local both = describe("pequeno", small_k) .. ", " .. describe("grande", big_k)

-- Timings stay printed because they are the number the issue reported, but they
-- do not decide anything: on an emulated target they are noise.
local function time(f)
  local c = os.clock()
  local r = f(1e6)
  return os.clock() - c, r
end
local ts, rs = time(small)
local tb, rb = time(big)
print(("  0x576aa478: %.3f s, resultado %d"):format(ts, rs))
print(("  0xd76aa478: %.3f s, resultado %d"):format(tb, rb))
print(("  razão grande/pequeno: %.1fx"):format(tb / (ts > 0 and ts or 1e-9)))

if not small_k or not big_k then
  print("verdict: FAIL  não capturei traço dos dois casos -- " .. both)
  os.exit(1)
end
if big_k.convs > small_k.convs or big_k.tobits > small_k.tobits then
  print(("verdict: PASS  custo do #1561 presente e aceito (DEBT-060, ADR-056) -- " .. both))
else
  print(("verdict: SKIP  as duas formas coincidem neste alvo -- " .. both ..
         "; o custo do #1561 aqui é de tempo, não de forma"))
end
