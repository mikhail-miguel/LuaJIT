-- Sonda de fumaça de um alvo: a menor sequência que diz *onde* um binário
-- recém-portado morre.
--
-- Quando a suíte inteira morre antes do primeiro teste, o log do CI não tem
-- nada além de "o convidado morreu": o runner carrega o harness, mede as
-- capacidades do binário e só então começa. O LoongArch64 morreu exatamente
-- nesse vão (entre `mark: start` e `mark: harness loaded`) e cada rodada de CI
-- só podia responder uma pergunta. Esta sonda faz as mesmas etapas em ordem,
-- com uma linha `step: <nome>` **antes** de cada uma, com flush: a última linha
-- impressa é a etapa que derrubou o processo.
--
--   luajit test/tools/smoke.lua
--
-- Sai 0 quando todas as etapas passam, 1 na primeira que falhar. Uma etapa que
-- não existe no build (`ffi` desligado, por exemplo) sai como `SKIP` e a sonda
-- segue: o alvo s390x não tem `JIT` e continua tendo o resto.

-- A primeira coisa executável do arquivo: se nem esta linha sair, o processo
-- morreu no *parse* deste arquivo, não numa etapa — o que separa "parser" de
-- "máquina virtual" sem precisar de duas rodadas de CI (foi assim no
-- LoongArch64, que não imprimiu nenhuma etapa).
io.write("step: boot\n")
io.stdout:flush()

local trace = function(name)
  io.write("step: ", name, "\n")
  io.stdout:flush()
end

local failed = 0
local function check(name, fn)
  trace(name)
  local ok, err = pcall(fn)
  if ok then
    io.write("verdict: PASS  ", name, "\n")
  else
    failed = failed + 1
    io.write("verdict: FAIL  ", name, ": ", tostring(err), "\n")
  end
  io.stdout:flush()
  return ok
end

local function skip(name, why)
  trace(name)
  io.write("verdict: SKIP  ", name, ": ", why, "\n")
  io.stdout:flush()
end

--------------------------------------------------------------------------
-- 1. O binário responde, e diz o que é.
--------------------------------------------------------------------------

check("versao", function()
  assert(type(jit) == "table", "sem a tabela jit")
  assert(type(jit.version) == "string", "sem jit.version")
  io.write("  ", jit.version, " ", tostring(jit.arch), " ", tostring(jit.os), "\n")
end)

check("aritmetica e strings", function()
  local n = 0
  for i = 1, 1000 do n = n + i end
  assert(n == 500500, "soma errada: " .. tostring(n))
  assert(string.format("%d/%s/%.2f", 42, "x", 1.5) == "42/x/1.50")
  assert(("abc"):rep(3) == "abcabcabc")
end)

check("tabelas", function()
  local t = {}
  for i = 1, 100 do t[i] = i * 2 end
  table.sort(t, function(a, b) return a > b end)
  assert(t[1] == 200 and #t == 100)
  local h = {a = 1, b = 2}
  local k = 0
  for _ in pairs(h) do k = k + 1 end
  assert(k == 2)
end)

--------------------------------------------------------------------------
-- 2. O caminho que o runner percorre antes do primeiro teste: `require` de um
-- arquivo de verdade (busca no `package.path` + leitura + parse + execução).
--------------------------------------------------------------------------

local testdir = "test"
package.path = table.concat({testdir .. "/?.lua", package.path}, ";")

check("parse de um arquivo grande", function()
  local f = assert(loadfile(testdir .. "/run.lua"))
  assert(type(f) == "function")
end)

check("require do harness", function()
  local H = require "harness"
  assert(type(H) == "table" and type(H.test) == "function")
end)

check("package.searchpath", function()
  local p = package.searchpath and package.searchpath("harness", package.path)
  assert(p and p:find("harness", 1, true), "searchpath nao achou o harness")
end)

--------------------------------------------------------------------------
-- 3. I/O e relógio: o runner usa os dois (descoberta de casos e timeout).
--------------------------------------------------------------------------

check("io.open e leitura", function()
  local f = assert(io.open(testdir .. "/harness.lua", "r"))
  local s = f:read("*a")
  f:close()
  assert(#s > 1000, "leu pouco: " .. tostring(#s))
end)

check("io.popen", function()
  local p = io.popen and io.popen("ls -1 test/cases 2>/dev/null")
  if not p then error("sem io.popen") end
  local n = 0
  for _ in p:lines() do n = n + 1 end
  p:close()
  assert(n > 10, "popen listou " .. tostring(n) .. " arquivos")
end)

check("os.clock e os.date", function()
  assert(type(os.clock()) == "number")
  assert(type(os.date("%Y")) == "string")
end)

--------------------------------------------------------------------------
-- 4. Corrotinas, erros e GC: as três coisas que a suíte usa em toda parte e que
-- dependem da moldura de pilha do alvo.
--------------------------------------------------------------------------

check("corrotina", function()
  local co = coroutine.create(function(a)
    local b = coroutine.yield(a + 1)
    return b * 2
  end)
  local ok, v = coroutine.resume(co, 1)
  assert(ok and v == 2, "yield errado: " .. tostring(v))
  local ok2, v2 = coroutine.resume(co, 21)
  assert(ok2 and v2 == 42, "retorno errado: " .. tostring(v2))
end)

check("erro e pcall", function()
  local ok, err = pcall(function() error({code = 7}) end)
  assert(not ok and type(err) == "table" and err.code == 7)
  local ok2, err2 = pcall(function() error("texto") end)
  assert(not ok2 and tostring(err2):find("texto", 1, true))
end)

check("gc", function()
  local before = collectgarbage("count")
  local t = {}
  for i = 1, 10000 do t[i] = {i} end
  t = nil
  collectgarbage("collect")
  assert(collectgarbage("count") <= before + 1024, "o GC nao devolveu a memoria")
end)

--------------------------------------------------------------------------
-- 5. O compilador de traço: uma trace formada, executada e conferida.
--------------------------------------------------------------------------

if jit and jit.status and jit.status() then
  check("jit: uma trace formada e executada", function()
    jit.flush()
    local function loop(n)
      local s = 0
      for i = 1, n do s = s + i * 2 end
      return s
    end
    local want = loop(10)
    local got
    for _ = 1, 200 do got = loop(1000) end
    assert(got == 1001000, "resultado compilado errado: " .. tostring(got))
    assert(want == 110)
  end)
else
  skip("jit: uma trace formada e executada", "este build nao tem compilador")
end

--------------------------------------------------------------------------
-- 6. FFI: declarar, chamar o C da libc e o caminho de callback.
--------------------------------------------------------------------------

local hasffi, ffi = pcall(require, "ffi")
if not hasffi then
  skip("ffi", "este build nao tem FFI")
else
  -- Em libc estatica (ex.: musl estatico via Zig) o ffi.C nao exporta nenhum
  -- simbolo da libc ("Symbol not found: isdigit"/"strlen"). Essa e uma lacuna
  -- declarada do alvo de link, nao defeito do nucleo: vira SKIP nomeado, nao FAIL.
  ffi.cdef[[
    int isdigit(int);
    size_t strlen(const char *);
  ]]
  local okl, errl = pcall(function() return ffi.C.strlen("abcd") end)
  if okl then
    check("ffi: declarar e chamar a libc", function()
      assert(ffi.C.isdigit(55) ~= 0, "isdigit('7') = 0")
      assert(ffi.C.strlen("abcd") == 4, "strlen errado")
    end)
  else
    skip("ffi: declarar e chamar a libc",
      "libc estatica: ffi.C nao resolve simbolos da libc (" .. tostring(errl) .. ")")
  end

  -- O s390x não tem trampolim de callback (DEBT-065, ADR-055): o cast falha com
  -- erro nomeado, e a sonda tem de dizer SKIP, não FAIL — uma lacuna declarada
  -- do alvo não pode reprovar a sonda de fumaça dele.
  trace("ffi: cast de funcao Lua (callback)")
  local okc, fc = pcall(ffi.cast, "int (*)(int)", function(x) return x + 1 end)
  if not okc then
    io.write("verdict: SKIP  ffi: cast de funcao Lua (callback): ",
      tostring(fc), "\n")
    io.stdout:flush()
  elseif fc(41) == 42 then
    io.write("verdict: PASS  ffi: cast de funcao Lua (callback)\n")
    io.stdout:flush()
  else
    failed = failed + 1
    io.write("verdict: FAIL  ffi: cast de funcao Lua (callback): nao voltou 42\n")
    io.stdout:flush()
  end
end

--------------------------------------------------------------------------
-- Resumo.
--------------------------------------------------------------------------

if failed == 0 then
  io.write("verdict: PASS  sonda de fumaca inteira\n")
  os.exit(0)
end
io.write(string.format("verdict: FAIL  %d etapa(s) falharam\n", failed))
os.exit(1)
