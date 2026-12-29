-- A sonda mínima do `<close>` em mips e mips64 (segunda frente do DEBT-075):
-- qual passo do fechamento de escopo derruba o convidado, ou qual passo devolve
-- a ordem errada?
--
-- Ela não é um caso da suíte (o `54_tbc` é): é o bisturi que diz *onde* o
-- processo morre. Cada passo imprime `passo: <n> <descrição>` e descarrega o
-- `stdout` na hora — sem o `flush`, um `SIGSEGV` leva embora o buffer. O último
-- `passo:` impresso é o que morreu; o `verdict:` final só sai se todos
-- sobreviverem e concordarem.
--
-- Uso: luajit test/tools/mips/tbcprobe.lua   (IDIV_NOJIT=1 desliga o JIT)
-- Saída: uma linha por passo e `verdict: PASS|FAIL ...` no fim.

local jit_on = true
if os.getenv("IDIV_NOJIT") then jit_on = false end
if jit then
  if jit_on then jit.on() else jit.off() end
end

local function out(s)
  io.stdout:write(s, "\n")
  io.stdout:flush()
end

local n, ruim = 0, 0

-- Modo seletivo: `TBC_ONLY=2,7` roda só os passos listados, cada um no próprio
-- processo. É o que separa *qual forma* de declaração mata o convidado: com
-- todos os passos no mesmo processo, o primeiro que morre esconde os outros.
local only, seletivo = {}, false
for v in (os.getenv("TBC_ONLY") or ""):gmatch("%d+") do
  only[tonumber(v)] = true; seletivo = true
end

local function passo(desc, f, want)
  n = n + 1
  if seletivo and not only[n] then return end
  out(("passo: %d %s"):format(n, desc))
  local ok, got = pcall(f)
  if not ok then
    out(("passo: %d ERRO %s"):format(n, tostring(got)))
    ruim = ruim + 1
  elseif want ~= nil and got ~= want then
    out(("passo: %d DIFERENTE obtido %s esperado %s"):format(n, tostring(got), tostring(want)))
    ruim = ruim + 1
  else
    out(("passo: %d ok %s"):format(n, tostring(got)))
  end
end

out(("arch: %s  jit: %s"):format(jit and jit.arch or "sem jit",
                                 tostring(jit and jit.status() or false)))

-- O coletor roda antes de qualquer passo se o ambiente pedir: se a morte sair
-- do `<close>` e passar a depender de um ciclo, o que morre e' o coletor, nao o
-- fechamento de escopo.
if os.getenv("TBC_NOGC") then
  collectgarbage("stop")
  out(("coletor parado, memória em uso %s KB"):format(tostring(collectgarbage("count"))))
end

-- 0. O coletor sozinho: se isto morre, o `<close>` não tem culpa nenhuma.
passo("um ciclo do coletor com lixo alocado", function()
  local t = {}
  for i = 1, 2000 do t[i] = {i} end
  collectgarbage("collect")
  return "ok"
end, "ok")

-- 1. nil e false: aceitos sem __close e sem nenhum registro. O passo é
--    subdividido em marcas porque a declaração (BC_TBC) e a saída do bloco
--    (BC_UCLO) são handlers diferentes: a última marca impressa diz qual dos
--    dois morreu.
passo("nil <close> num bloco", function()
  local ok = false
  out("  marca: antes do bloco")
  do
    out("  marca: antes da declaração")
    local x <close> = nil
    out("  marca: depois da declaração")
    ok = true
  end
  out("  marca: depois do bloco")
  return ok
end, true)

passo("false <close> num bloco", function()
  local ok = false
  do
    out("  marca: antes da declaração (false)")
    local x <close> = false
    out("  marca: depois da declaração (false)")
    ok = true
  end
  return ok
end, true)

-- 2. um fechável de verdade: __close no fim do bloco, com nil de erro.
passo("um fechável, __close no fim do bloco", function()
  local fechou, erro = 0, "nunca"
  do
    local x <close> = setmetatable({}, {__close = function(o, e)
      fechou = fechou + 1; erro = e == nil and "nil" or tostring(e)
    end})
  end
  return ("%d/%s"):format(fechou, erro)
end, "1/nil")

-- 3. dois fecháveis: ordem inversa da declaração.
passo("dois fecháveis, ordem inversa", function()
  local log = {}
  local function mk(name)
    return setmetatable({}, {__close = function() log[#log+1] = name end})
  end
  do
    local a <close> = mk("a")
    local b <close> = mk("b")
    log[#log+1] = "corpo"
  end
  return table.concat(log, " ")
end, "corpo b a")

-- 4. saída por break e por return fecham igual.
passo("break fecha o pendente", function()
  local log = {}
  for i = 1, 3 do
    local x <close> = setmetatable({}, {__close = function() log[#log+1] = i end})
    if i == 2 then break end
  end
  return table.concat(log, " ")
end, "1 2")

passo("return fecha o pendente", function()
  local log = {}
  local function f()
    local x <close> = setmetatable({}, {__close = function() log[#log+1] = "x" end})
    return "retorno"
  end
  local r = f()
  return r .. " " .. table.concat(log, " ")
end, "retorno x")

-- 5. desenrolar de erro: __close recebe o objeto do erro.
passo("erro desenrola e __close recebe o erro", function()
  local recebido = "nunca"
  local ok, err = pcall(function()
    local x <close> = setmetatable({}, {__close = function(o, e)
      recebido = tostring(e)
    end})
    error("boom", 0)
  end)
  return ("%s/%s/%s"):format(tostring(ok), tostring(err), recebido)
end, "false/boom/boom")

-- 6. um laço quente, que é o que o regression/11 exercita.
passo("laço de 3 com nil", function()
  local iters = 0
  for i = 1, 3 do
    local x <close> = nil
    iters = iters + 1
  end
  return iters
end, 3)

passo("laço de 100 com nil", function()
  local iters = 0
  for i = 1, 100 do
    local x <close> = nil
    iters = iters + 1
  end
  return iters
end, 100)

passo("laço de 100 com fechável reusado", function()
  local fechou = 0
  local obj = setmetatable({}, {__close = function() fechou = fechou + 1 end})
  for i = 1, 100 do
    local x <close> = obj
  end
  return fechou
end, 100)

passo("laço de 100 com fechável novo", function()
  local fechou = 0
  local function mk()
    return setmetatable({}, {__close = function() fechou = fechou + 1 end})
  end
  for i = 1, 100 do
    local x <close> = mk()
  end
  return fechou
end, 100)

-- 7. corrotina suspensa: coroutine.close fecha o que ficou pendente.
passo("coroutine.close fecha o pendente", function()
  local log = {}
  local co = coroutine.create(function()
    local x <close> = setmetatable({}, {__close = function() log[#log+1] = "co" end})
    coroutine.yield()
  end)
  coroutine.resume(co)
  coroutine.close(co)
  return table.concat(log, " ")
end, "co")

if ruim == 0 then
  out(("verdict: PASS  %d passos"):format(n))
else
  out(("verdict: FAIL  %d de %d passos"):format(ruim, n))
end
