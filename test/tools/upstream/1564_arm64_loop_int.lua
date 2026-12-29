-- Upstream issue #1564, "ARM64: incorrect code for integer arithmetic inside of
-- loops".
--
-- With 14 integer locals updated in a loop (register pressure), the compiled
-- code returned a value the interpreter does not: 1360457 against 2042242.
-- Commenting out v14 made the difference go away, which points at the register
-- allocation of the loop body, not at the arithmetic.
--
-- Fixed on stage 28: the constant that IR[35] needed was derived by emit_kdelta()
-- from the register IR[34] writes (ADR-057). The probe is now part of the gate
-- (`make upstream-gate`) and the case that keeps it honest is
-- test/cases/regression/21_arm64_kdelta_dest.lua.
--
-- The probe runs the same function with the JIT off and on, in the same process,
-- and compares. It is gated to arm64 because that is where it was reported;
-- elsewhere the numbers agree and the probe would only be a repeat of the
-- interpreter.

if jit.arch ~= "arm64" then
  print("verdict: SKIP  o relato é do arm64; aqui jit.arch = " .. tostring(jit.arch))
  return
end

local function f()
  local v1,v2,v3,v5,v6,v7,v8,v9,v10,v11,v12,v13,v14 = 1,2,3,5,6,7,8,9,10,11,12,13,14
  for i = 1, 200 do
    v7 = v3 + 680572
    v5 = v6 + 680170
    v10 = v8 + 681863
    v14 = 681854 - v11
    v3 = 681788 - v7
    v8 = v2 + 681103
    v11 = v1 + 679702
    v12 = 679796 - v7
    v2 = 679669 - v2
    v7 = v13 + 679668
    v6 = 681828 - v9
    v1 = v1 + 679981
    v13 = v8 + 680503
    v9 = v8 + 681472
  end
  return v9
end

-- Leitura da forma do traço: `jit.util.irnames` não existe nesta árvore e
-- `-jdump` não está no binário, então o traço é lido por `jit.util.traceir` mais
-- os nomes de `jit.vmdef.irnames` (test/tools/upstream/irshape.lua). O IR é o
-- mesmo em qualquer arquitetura: o que muda é o que o alocador de registradores
-- faz com ele, e é por isso que a listagem viaja para a anotação do CI.
local ir = dofile("test/tools/upstream/irshape.lua")
local traces = {}
if ir.available() then
  jit.attach(function(what, tr, func)
    if what == "stop" and func == f then traces[#traces + 1] = tr end
  end, "trace")
end

-- Localizador: o mesmo corpo, devolvendo os catorze valores em vez de um. O
-- oráculo continua sendo `f` -- devolver catorze valores é outra forma de saída,
-- e a diferença pode perfeitamente sumir só por causa dela. Ele serve para dizer
-- *qual* variável sai errada e de quanto, quando o oráculo reprova: uma diferença
-- igual a uma das constantes, ou a uma das variáveis, aponta a instrução.
local function g(n)
  local v1,v2,v3,v5,v6,v7,v8,v9,v10,v11,v12,v13,v14 = 1,2,3,5,6,7,8,9,10,11,12,13,14
  for i = 1, n do
    v7 = v3 + 680572
    v5 = v6 + 680170
    v10 = v8 + 681863
    v14 = 681854 - v11
    v3 = 681788 - v7
    v8 = v2 + 681103
    v11 = v1 + 679702
    v12 = 679796 - v7
    v2 = 679669 - v2
    v7 = v13 + 679668
    v6 = 681828 - v9
    v1 = v1 + 679981
    v13 = v8 + 680503
    v9 = v8 + 681472
  end
  return v1, v2, v3, v5, v6, v7, v8, v9, v10, v11, v12, v13, v14
end

local VN = {"v1", "v2", "v3", "v5", "v6", "v7", "v8", "v9", "v10", "v11",
            "v12", "v13", "v14"}

jit.off(f)
local interpreted = f()
jit.on(f)
local compiled = f()

jit.off(g)
local gs = {g(200)}
jit.on(g)
local gc = {g(200)}

local function diag(fmt, ...)
  print("diag: " .. fmt:format(...))
end

if compiled == interpreted then
  print("verdict: PASS  compilado " .. compiled .. " == interpretado " .. interpreted)
else
  print("verdict: FAIL  compilado " .. compiled .. " ~= interpretado " .. interpreted)
  diag("%d traço(s) de f; compilado %d, interpretado %d", #traces, compiled, interpreted)
  local first_bad = false
  for i = 1, #VN do
    if gs[i] ~= gc[i] then
      first_bad = true
      diag("%s: compilado %s, interpretado %s (diferença %s)", VN[i],
           tostring(gc[i]), tostring(gs[i]), tostring(gc[i] - gs[i]))
    end
  end
  if not first_bad then
    diag("o localizador concorda nos 14 valores: a diferença está na saída de f")
  end
  local tr = traces[#traces]
  local ops = ir.ops(tr)
  if not ops then
    diag("sem IR para ler (jit.util/vmdef ausentes)")
    os.exit(1)
  end
  diag("traço %d: %s", tr, ir.counts(ops))
  local ju = require "jit.util"
  local mcode, _, loop = ju.tracemc(tr)
  diag("mcode %d bytes, laço a partir de +%d", #mcode, loop)
  -- O IR abaixo é o mesmo em qualquer arquitetura; a desmontagem é do alvo.
  -- Juntos dizem o que o alocador de registradores fez com os 14 PHIs.
  for line in ir.format(ops):gmatch("[^\n]+") do print("pack: " .. line) end
  -- A desmontagem começa no laço: o corpo do laço é onde os 14 PHIs disputam
  -- registrador e onde as recargas de pilha aparecem.
  for _, line in ipairs(ir.mcode_text(tr, 220, loop) or {}) do
    print("pack: " .. line)
  end
  os.exit(1)
end
