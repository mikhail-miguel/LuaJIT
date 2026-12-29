-- Upstream issue #1562, the *cause* side: after LOOP the copy of a `num` use
-- cites the whole `ALOAD` of the slot, without the `CONV num.int` that the
-- floating-point use asks for.
--
-- WHY THIS PROBE EXISTS (DEBT-067)
--   The sibling probe `1562_arm64_sigill.lua` catches the *symptom* on arm64: it
--   scans machine code for an instruction that the encoding rules do not allow.
--   The symptom is one architecture deep; the cause is in the IR, which is
--   portable. This probe reads the IR of the same program and looks for the
--   shape directly: a `num` consumer whose operand is an `ALOAD` of type `int`
--   with no `CONV num.int` in between. That is exactly what the reference
--   implementation's answer (emit the CONV at the copy) would remove; while the
--   answer is "let the back-end convert" (ADR-058), the shape stays and this
--   probe stays FAIL where the shape appears.
--
--   It runs on any target with a JIT, which is the point: the four JIT targets
--   get the same reading, and a target that never shows the shape (the slot is
--   `num` there) says so in the verdict instead of skipping silently.
--
-- The program is the reporter's, the same one the sibling probe compiles.

local ir = dofile("test/tools/upstream/irshape.lua")
if not ir.available() then
  print("verdict: SKIP  sem jit.util.traceir/jit.vmdef neste build")
  return
end
if not jit.status() then
  print("verdict: SKIP  JIT desligado neste alvo")
  return
end

local function allocate(needs, weights, food)
  local got, open = {}, {}
  for i = 1, #needs do
    got[i] = 0
    open[#open + 1] = i
  end
  local left = food
  while #open > 0 and left > 1e-9 do
    local weighted = 0
    for _, i in ipairs(open) do
      weighted = weighted + needs[i] * weights[i]
    end
    if weighted <= 0 then break end
    local scale = left / weighted
    local still_open, filled = {}, false
    for _, i in ipairs(open) do
      if got[i] + needs[i] * weights[i] * scale >= needs[i] then
        left = left - (needs[i] - got[i])
        got[i] = needs[i]
        filled = true
      else
        still_open[#still_open + 1] = i
      end
    end
    if not filled then
      for _, i in ipairs(open) do
        got[i] = got[i] + needs[i] * weights[i] * scale
      end
      left = 0
    end
    open = still_open
  end
  return got
end

local function F(x) return (x + 0.5) - 0.5 end

local CALLS = {
  { { F(48) }, { 3 }, F(48) },
  { { 40.800000000000004 }, { 3 }, 40.800000000000004 },
  { { 60, F(51), F(24), F(9) }, { 3, 1, 1, 1 }, F(144) },
  { { 60, 60 }, { 1, 3 }, F(120) },
  { { 60, F(51), F(24), F(51), F(24) }, { 1, 1, 1, 1, 1 }, F(210) },
  { { F(51) }, { 3 }, F(51) },
  { { F(51), F(48), 60 }, { 3, 1, 1 }, F(159) },
  { { 40.800000000000004 }, { 3 }, 40.800000000000004 },
  { { 60, F(51), F(51), F(9), F(51) }, { 1, 1, 1, 1, 1 }, F(222) },
  { { 60, F(51), F(24) }, { 1, 1, 1 }, F(135) },
  { { F(48) }, { 3 }, F(48) },
  { { 60, F(51), F(48), F(48), F(48) }, { 3, 1, 1, 1, 1 }, F(255) },
  { { F(48), F(36), F(36), F(51) }, { 1, 1, 1, 1 }, F(171) },
  { { F(51), 60 }, { 1, 3 }, F(111) },
}

-- A `num` consumer that reads, straight, an `ALOAD` of type `int`: the copy
-- after LOOP that lost its CONV. CARG/LDINT do not count (they are typed by
-- definition); only the FPMATH/logic ops that asked for a number do.
local CONSUMERS = {
  ADD = true, SUB = true, MUL = true, DIV = true, MOD = true, POW = true,
  -- CONV num.int over an int ALOAD *is* the fix, so it is not listed here.
  TOBIT = false,
  ULT = true, ULE = true, UGT = true, UGE = true, ULT = true, UGE = true,
  MIN = true, MAX = true, ABS = true, FPMATH = true,
}

local hits, traces = 0, 0
local first = nil

-- Classifier, over a list of ops (the one `ir.ops` returns). Separated from the
-- trace loop so that `--self-test` can feed it the shape by hand: a probe that
-- cannot fail on the shape it was written for says nothing when it passes.
local function scan_ops(ops)
  if not ops then return 0 end
  local n = 0
  for i = 0, #ops do
    local o = ops[i]
    if CONSUMERS[o.name] and ir.type_name(o.ty) == "NUM" then
      for _, r in ipairs({ o.op1, o.op2 }) do
        local src = r >= 0 and ops[r] or nil
        if src and src.name == "ALOAD" and ir.type_name(src.ty) == "INT" then
          n = n + 1
          first = first or { at = i, use = o, load = src }
        end
      end
    end
  end
  return n
end

local function scan(tr)
  local ops = ir.ops(tr)
  local n = scan_ops(ops)
  if ops then traces = traces + 1 end
  if n > 0 then
    hits = hits + n
    if first and not first.tr then first.tr = tr end
  end
end

if arg and arg[1] == "--self-test" then
  -- IRT_INT = 19, IRT_NUM = 14 (src/lj_ir.h); the names come from ir.type_name.
  -- `ir.ops` is 0-based, like `jit.util.traceir`: #ops is the last index.
  local shape = {}
  shape[0] = { i = 0, name = "ALOAD", ty = 19, op1 = 1, op2 = 0 }   -- int ALOAD
  shape[1] = { i = 1, name = "MUL",   ty = 14, op1 = 0, op2 = -1 }  -- num MUL reads it
  shape[2] = { i = 2, name = "CONV",  ty = 14, op1 = 0, op2 = 0 }   -- the fix, not a miss
  local n = scan_ops(shape)
  print(("verdict: %s  auto-teste achou %d de 1 (o CONV nao conta)")
          :format(n == 1 and "PASS" or "FAIL", n))
  return
end

local util = require "jit.util"
jit.attach(function(what, tr)
  if what == "stop" then scan(tr) end
end, "trace")

for round = 1, 200 do
  jit.flush()
  for _, call in ipairs(CALLS) do
    allocate(call[1], call[2], call[3])
  end
end

jit.attach(function() end, "")

if traces == 0 then
  print("verdict: SKIP  nenhum traço se formou neste alvo")
  return
end

if hits == 0 then
  print(("verdict: PASS  %d traco(s), nenhum uso num lendo ALOAD int sem CONV"):format(traces))
else
  print(("verdict: FAIL  %d uso(s) num lendo ALOAD int sem CONV, em %d traco(s)")
        :format(hits, traces))
  local f = first
  print(("diag: primeiro no traco %d, uso [%02d] %s %s, carga [%02d] %s %s")
        :format(f.tr, f.at, f.use.name, ir.type_name(f.use.ty),
                f.load.i, f.load.name, ir.type_name(f.load.ty)))
  -- The window travels as `diag:` lines: the runner publishes those and the
  -- multiarch job greps for them, while the plain IR dump only reaches the
  -- artifact, which the environment that iterates the probes cannot read
  -- (DEBT-045). Three windows, because the question is *where* the CONV went:
  -- around the accusation, around the LOOP that closes the trace, and the tail
  -- where the PHIs and the RENAMEs are.
  -- The trace of the first hit is already gone: the rounds keep flushing, and
  -- `ir.ops` needs the trace alive. A second pass stops at the first hit, so the
  -- window below is read from a live trace (checked on arm64: without this the
  -- window was always empty, and the diag line was the only thing published).
  local dump
  hits, traces, first = 0, 0, nil
  for round = 1, 200 do
    jit.flush()
    for _, call in ipairs(CALLS) do
      allocate(call[1], call[2], call[3])
    end
    if hits > 0 then dump = first break end
  end
  local ops = dump and ir.ops(dump.tr)
  if not ops then print("diag: sem traco vivo para a janela") end
  if ops then
    local function window(label, from, to)
      from = math.max(0, from)
      to = math.min(#ops, to)
      local text = ir.format(ops, from, to)
      for line in text:gmatch("[^\r\n]+") do print("diag: " .. label .. " " .. line) end
    end
    window("uso:", dump.at - 8, dump.at + 3)
    for i = 0, #ops do
      if ops[i].name == "LOOP" or ops[i].name == "PHI" then
        window("laco:", i - 2, i + 6)
        break
      end
    end
    window("fim:", #ops - 5, #ops)
  end
end
