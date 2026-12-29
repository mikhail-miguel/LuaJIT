-- Upstream issue #1562, "ARM64: after LOOP, num MUL/ULT use an int ALOAD
-- without CONV, emitting an invalid instruction".
--
-- In a loop trace the copy of a `num MUL`/`num ULT` after LOOP took the integer
-- ALOAD of the same slot as operand, with no CONV. The FP use put that ALOAD in
-- an FPR (d11 = RID 43), and the integer instruction was then encoded with
-- register 43 in a 5-bit field: `cmp x19, x11, lsr #32` with bit 21 set is an
-- unallocated encoding (SIGILL when executed), and `mov w11, w11` became
-- `mvn w11, w11`.
--
-- Which traces form depends on the randomized abort penalties, so the script
-- compiles the same calls afresh in rounds and scans each trace's machine code
-- for the invalid word instead of waiting for it to be executed. It only means
-- anything on arm64: elsewhere the encoding rules are different, so the probe
-- skips.
--
-- Reported against b82d612, our base. Adapted from the reproducer in the issue
-- (which is the reporter's Lua code, MIT like the project); the scan and the
-- verdict line are ours.
--
-- No fork este defeito está corrigido desde a etapa 29: a guarda de tipo de
-- `asm_ahuvload()` emitia `A64I_CMPx | A64F_SH(A64SH_LSR, 32)` com o registrador
-- do ALOAD inteiro, que o uso em ponto flutuante tinha posto numa FPR (RID 43);
-- `A64F_M(43)` sem máscara ligava o bit 21 da palavra. A carga passa por um GPR
-- e a FPR recebe `FCVT_F64_S32` (ADR-058), e o caso
-- `test/cases/regression/22_arm64_int_aload_fp.lua` pina o mesmo programa. A
-- sonda fica: é ela que cobre as rodadas, e o upstream segue com o issue aberto.

if jit.arch ~= "arm64" then
  print("verdict: SKIP  o relato é do arm64; aqui jit.arch = " .. tostring(jit.arch))
  return
end

local ffi = require "ffi"
local util = require "jit.util"

-- O número do traço e o deslocamento da primeira palavra inválida ficam
-- anotados para a listagem do fim: dentro do retorno de `trace` não se escreve
-- nada (alocar durante o stop de um traço não é lugar para isso), e o traço
-- ainda existe quando o laço de rodadas termina, porque o `jit.flush()` é no
-- começo da rodada seguinte.
local bad, first_tr, first_off, first_w = 0
jit.attach(function(what, tr)
  if what ~= "stop" then return end
  local mcode, addr = util.tracemc(tr)
  if not addr then return end
  local words = ffi.cast("const uint32_t *", addr)
  for i = 0, #mcode / 4 - 1 do
    local w = words[i]
    -- ADD/SUB (extended register) with the shift field set: unallocated.
    if bit.band(w, 0x1f200000) == 0x0b200000 and bit.band(w, 0x00c00000) ~= 0 then
      if bad == 0 then first_tr, first_off, first_w = tr, 4 * i, w % 2^32 end
      bad = bad + 1
    end
  end
end, "trace")

local ir = dofile("test/tools/upstream/irshape.lua")

local function diag(fmt, ...)
  print("diag: " .. fmt:format(...))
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

local first
for round = 1, 400 do
  jit.flush()
  for _, call in ipairs(CALLS) do
    allocate(call[1], call[2], call[3])
  end
  if bad > 0 then first = round break end
end

if bad == 0 then
  print("verdict: PASS  nenhuma instrucao invalida em 400 rodadas")
else
  print(("verdict: FAIL  %d palavra(s) invalida(s), primeira na rodada %d"):format(bad, first))
  local mcode, addr = util.tracemc(first_tr)
  diag("primeira palavra 0x%08x no traço %d, +%d de %d bytes",
       first_w, first_tr, first_off, mcode and #mcode or 0)
  local ops = ir.ops(first_tr)
  diag("%s", ops and ir.counts(ops) or "sem IR para ler")
  if addr and addr < 0 then addr = addr + 2^32 end
  local lines = ir.mcode_text(first_tr, 240)
  if lines then
    local want = ("%x"):format(addr + first_off)
    for _, line in ipairs(lines) do
      if line:sub(1, #want + 1) == want .. " " then
        diag("desmontagem da palavra: %s", line:gsub("^%s+", ""))
        break
      end
    end
  end
  -- O IR inteiro e a desmontagem do traço: é o caso antes, para a comparação
  -- com a correção depois.
  if ops then
    for line in ir.format(ops):gmatch("[^\n]+") do print("pack: " .. line) end
  end
  for _, line in ipairs(lines or {}) do print("pack: " .. line) end
  os.exit(1)
end
