-- A sonda mínima do DEBT-075: qual operação de divisão inteira de cdata derruba
-- o convidado em mips e mips64?
--
-- Ela não é um caso da suíte (a suíte já tem o `53_cdata_idiv`): é o bisturi que
-- diz *onde* o processo morre. Cada operação imprime `check: <n> <descrição>` e
-- descarrega o `stdout` na hora — sem o `flush`, um `SIGSEGV` leva embora o
-- buffer e a sonda não responde nada. O último `check:` impresso é a operação
-- que morreu; o `verdict:` final só sai se todas sobreviverem e concordarem.
--
-- Uso: luajit test/tools/mips/idivprobe.lua [--no-jit]
-- Saída: uma linha por operação e `verdict: PASS|FAIL ...` no fim.

local jit_on = true
for i = 1, #arg do
  if arg[i] == "--no-jit" then jit_on = false end
end
-- O passo do CI passa pelo Makefile, que põe o binário e o emulador no comando:
-- uma flag depois do nome do script vira opção do `luajit`, não argumento. A
-- variável de ambiente é o caminho que não depende de ordem.
if os.getenv("IDIV_NOJIT") then jit_on = false end
if jit then
  if jit_on then jit.on() else jit.off() end
  jit.flush()
end

local function out(s)
  io.stdout:write(s, "\n")
  io.stdout:flush()
end

local n = 0
local function check(desc, f, want)
  n = n + 1
  out(("check: %d %s"):format(n, desc))
  local ok, got = pcall(f)
  if not ok then
    out(("check: %d ERRO %s"):format(n, tostring(got)))
    return false
  end
  if want ~= nil and got ~= want then
    out(("check: %d DIFERENTE obtido %s esperado %s"):format(n, tostring(got), tostring(want)))
    out(("feito: %d (diferente)"):format(n))
    return false
  end
  out(("check: %d ok %s"):format(n, tostring(got)))
  out(("feito: %d"):format(n))
  return true
end

local ffi = require("ffi")
local all_ok = true
local function acc(r) if not r then all_ok = false end end

out(("arch: %s  jit: %s"):format(jit and jit.arch or "sem jit", tostring(jit_on)))

-- 0. Isolado, antes de tudo: o `1 // 2` de número com número é a operação que
--    derruba o convidado quando chega no meio da lista. Se ele morre aqui
--    também, é determinístico; se passa aqui e morre lá, depende do estado.
acc(check("isolado: 1 // 2", function() return 1 // 2 end, 0))
acc(check("isolado: 1 // 2 de novo", function() return 1 // 2 end, 0))
-- `1 // 2` com as duas constantes pode ser dobrado no carregamento: o teste que
-- importa é o operando vindo de variável, que é o que o caso faz.
-- A conta sai em pedaços, com os operandos vindo de variáveis: se o `//` morre
-- e a divisão, o `math.floor` dela e o `%` passam, o que morre é o caminho do
-- `lj_vm_idiv`, não a aritmética de ponto flutuante.
acc(check("variável: x / y", function()
  local x, y = -9, -3
  return x / y
end, 3))
acc(check("variável: math.floor(x / y)", function()
  local x, y = -9, -3
  return math.floor(x / y)
end, 3))
acc(check("variável: x % y", function()
  local x, y = -9, -3
  return x % y
end, 0))
acc(check("variável: x - x % y", function()
  local x, y = -9, -3
  return x - x % y
end, -9))
acc(check("variável: x // y", function()
  local x, y = -9, -3
  return x // y
end, 3))
acc(check("tabela: t[1] // u[1]", function()
  local t, u = {-9}, {-3}
  return t[1] // u[1]
end, 3))

-- 1. O divisor de dois int64 pequenos, cada combinação de sinal. É o caminho
--    C (`lj_carith.c`), igual em todo alvo: se morre aqui, o problema é de
--    compilação/ABI, não de traço.
acc(check("7LL // 2LL", function() return tonumber(7LL // 2LL) end, 3))
acc(check("-7LL // 2LL", function() return tonumber(-7LL // 2LL) end, -4))
acc(check("7LL // -2LL", function() return tonumber(7LL // -2LL) end, -4))
acc(check("-7LL // -2LL", function() return tonumber(-7LL // -2LL) end, 3))

-- 2. O resto, que na mesma função pede `%` de 64 bits.
acc(check("7LL %% 2LL", function() return tonumber(7LL % 2LL) end, 1))
acc(check("-7LL %% 2LL", function() return tonumber(-7LL % 2LL) end, -1))

-- 3. A divisão exata e a não exata, que separam a correção do piso.
acc(check("6LL // 3LL", function() return tonumber(6LL // 3LL) end, 2))
acc(check("-6LL // 3LL", function() return tonumber(-6LL // 3LL) end, -2))

-- 4. Os extremos: INT64_MIN com -1 (o caso que arma o trap no x86) e com 2.
acc(check("INT64_MIN // -1", function() return tonumber(0x8000000000000000LL // -1LL) end,
          -9223372036854775807))
acc(check("INT64_MIN // 2", function() return tonumber(0x8000000000000000LL // 2LL) end,
          -4611686018427387904))

-- 5. Sem sinal: divisão simples.
acc(check("uint64 7 // 2", function() return tonumber(7ULL // 2ULL) end, 3))

-- 6. Divisor zero: tem de levantar, não derrubar o processo.
acc(check("7LL // 0LL levanta", function()
  local ok = pcall(function() return 7LL // 0LL end)
  return not ok
end, true))

-- 7. O metamétodo do metatype continua ganhando do caminho embutido.
acc(check("__idiv de metatype", function()
  local mt = {__idiv = function() return 42 end}
  local ct = ffi.metatype("struct { int x; }", mt)
  local v = ct()
  return tonumber(v // 1LL)
end, 42))

-- 8. O mesmo par de operações dentro de um laço, que é o que o traço compila.
acc(check("laço compilado de //", function()
  local sum = 0LL
  for i = 1, 300 do
    sum = sum + (i * 4LL // 2LL)
  end
  return tonumber(sum)
end, 90300))  -- sum(2i, i=1..300)

-- 9. O resto da superfície do caso `53_cdata_idiv`, que a primeira rodada da
--    sonda não cobria: número com cdata nos dois sentidos, cdata de 32 bits,
--    conversão que trunca, `ffi.istype`, e os extremos sem sinal.
acc(check("7 // 2LL (número com cdata)", function() return tonumber(7 // 2LL) end, 3))
acc(check("7LL // 2 (cdata com número)", function() return tonumber(7LL // 2) end, 3))
acc(check("7.5 // 2LL (conversão trunca)", function() return tonumber(7.5 // 2LL) end, 3))
acc(check("7LL // 2.5", function() return tonumber(7LL // 2.5) end, 3))
acc(check("ffi.new int // ffi.new int", function()
  return tonumber(ffi.new("int", 7) // ffi.new("int", 2))
end, 3))
acc(check("uint64 grande // 3", function()
  return tonumber(0xFFFFFFFFFFFFFFFFULL // 3ULL)
end, 6148914691236517205))
acc(check("7ULL // -1 (uint64 vence)", function() return tonumber(7ULL // -1) end, 0))
acc(check("ffi.istype int64", function()
  return ffi.istype("int64_t", 7LL // 2LL) and ffi.istype("uint64_t", 7LL // 2ULL)
end, true))
acc(check("laço quente do caso", function()
  local acc2, sum = 0LL, 0LL
  for i = 1, 400 do
    sum = sum + i * 1LL
    acc2 = acc2 + sum // 7LL
  end
  return tonumber(acc2) .. " " .. tonumber(sum)
end, "1535143 80200"))

-- 10. O nono teste do caso ("agrees with the float path"), quebrado nas peças,
--     porque é aí que o caso morre: `b * 1LL` (número com cdata), o `//` de
--     número com cdata, e o `//` de número com número, que na linguagem é a
--     divisão de piso em ponto flutuante.
acc(check("b * 1LL (número com cdata)", function() return tonumber((-3) * 1LL) end, -3))
acc(check("a // (b * 1LL)", function() return tonumber((-9) // ((-3) * 1LL)) end, 3))
acc(check("número // número (-9 // -3)", function() return -9 // -3 end, 3))
acc(check("número // número (-7 // 2)", function() return -7 // 2 end, -4))
acc(check("número // número (-7 // -2)", function() return -7 // -2 end, 3))
acc(check("número // número (7 // -2)", function() return 7 // -2 end, -4))
acc(check("número // número (-1 // 2)", function() return -1 // 2 end, -1))
acc(check("número // número (1 // 2)", function() return 1 // 2 end, 0))
acc(check("o laço do nono teste inteiro", function()
  local bad = 0
  for _, a in ipairs({-9, -7, -2, -1, 0, 1, 2, 7, 9}) do
    for _, b in ipairs({-3, -2, -1, 1, 2, 3}) do
      -- Um passo por linha: o último impresso é o passo que morreu.
      out(("par: %s // %s"):format(tostring(a), tostring(b)))
      out("  passo 1: b * 1LL")
      local c = b * 1LL
      out("  passo 2: a // c (número com cdata)")
      local q = a // c
      out("  passo 3: tonumber")
      local int = tonumber(q)
      out("  passo 4: a // b (número com número)")
      local num = a // b
      out("  passo 5: a comparação")
      if int ~= num then bad = bad + 1 end
      out(("par: %s // %s ok"):format(tostring(a), tostring(b)))
    end
  end
  return bad
end, 0))

out(("verdict: %s  %d operações"):format(all_ok and "PASS" or "FAIL", n))
if not all_ok then os.exit(1) end
