-- Sonda da cadeia de userdata pelo user value (ud->uv) na marcação.
--
-- POR QUE ELA EXISTE
--   O `gc_mark` deste fork marca `ud->uv` com `gc_marktv()` (a diferença em
--   relação ao público, que guarda um `void *` ali). `gc_marktv()` chama
--   `gc_mark()` de novo, que chama `gc_marktv()` de novo quando o valor é outro
--   userdata: uma cadeia `ud1.uv = ud2, ud2.uv = ud3, ...` vira recursão com um
--   quadro de pilha C por elo. A sonda mede onde a pilha acaba.
--
-- COMO USAR
--   GCUV_CHAIN=<n>  elos da cadeia (padrão: 1000000)
--   termina em `verdict: PASS <n>` quando sobrevive à coleta, e o processo
--   morre por SIGSEGV quando a recursão estoura a pilha C.

local n = tonumber(os.getenv("GCUV_CHAIN") or "1000000")

-- O setter é o do fork: `debug.setuservalue` grava o valor e passa pela
-- barreira (`lj_gc_barrier`), que é o caminho que o `__gc` de cdata usa.
assert(type(debug.setuservalue) == "function",
       "sem debug.setuservalue não há user value para encadear")

local head = newproxy(true)
local cur = head
for _ = 2, n do
  local nx = newproxy(true)
  debug.setuservalue(cur, nx)
  cur = nx
end

-- Só a cabeça fica viva: a cadeia inteira é alcançável por ela.
cur = nil
collectgarbage("collect")
cur = debug.getuservalue(head)

-- Caminhar a cadeia depois da coleta também prova que nada foi liberado.
local elos = 1
while cur ~= nil do
  elos = elos + 1
  cur = debug.getuservalue(cur)
end

if elos == n then
  print("verdict: PASS " .. elos)
else
  print("verdict: FAIL " .. elos .. " de " .. n)
  os.exit(1)
end
