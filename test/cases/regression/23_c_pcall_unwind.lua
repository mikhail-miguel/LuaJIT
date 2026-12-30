-- Regression: um erro levantado de dentro de funcao Lua chamada por C tem de
-- continuar apanhável pelo `pcall` (DEBT-070, no LoongArch64).
--
-- O caminho: `pcall(table.unpack, t, 1, 1)` chama uma funcao C, que le `t[1]`,
-- que dispara o `__index`, que e' funcao Lua e levanta erro. Para o erro
-- voltar ao `pcall` ele tem de atravessar o frame C de `table.unpack`, e quem
-- atravessa e' o desenrolador do sistema (libgcc/libunwind) guiado pelo
-- `.eh_frame` que o `.dasc` de cada alvo emite. Se o FDE do frame da VM estiver
-- errado, o desenrolador le os registradores salvos no lugar errado, o
-- `lj_err_unwind_dwarf` nao acha o `CFrame`, e o erro escapa como
-- `PANIC: unprotected error in call to Lua API` em vez de virar o segundo
-- retorno do `pcall`.
--
-- No LoongArch64 o FDE do `.eh_frame` saia sem `DW_CFA_def_cfa_offset`: o CFA
-- ficava `sp + 0` em vez de `sp + CFRAME_SIZE`, e todo o resto do frame era
-- lido 200 bytes abaixo (o `.debug_frame`, que so' serve a depurador, sempre
-- esteve certo). Antes da correcao, os casos de `__index` que erra sob
-- `table.unpack`/`ipairs`/`<close>` derrubavam 51 casos da suite daquele alvo.
--
-- O caso nao depende do alvo: em quem usa o unwind interno (iOS, consoles,
-- `LUAJIT_NO_UNWIND`) o erro nao atravessa o desenrolador do sistema e o
-- contrato e' o mesmo. Ele falha se qualquer um dos dois caminhos divergir.

local H = require "harness"

-- O primeiro caso passa pelo `table.unpack` da 5.2 (o que consulta `__index`);
-- a 5.1 desligada tira a funcao, nao o comportamento. O caso que nao a usa
-- continua rodando naquele build.
H.needs("table_unpack")

-- Uma tabela que erra na primeira leitura de qualquer chave ausente.
local function erroring()
  return setmetatable({}, {__index = function() error("boom", 0) end})
end

H.test("erro em funcao Lua chamada por C volta pelo pcall", function()
  local ok, err = pcall(table.unpack, erroring(), 1, 1)
  H.eq(false, ok, "o pcall tem de devolver false")
  H.eq("boom", err, "e a mensagem original")
end)

H.needs()

H.test("erro em funcao Lua chamada por C, no laco do ipairs", function()
  -- O `ipairs_aux` e' C e le o indice seguinte, que passa pelo `__index`.
  local ok, err = pcall(function()
    local n = 0
    for _ in ipairs(erroring()) do n = n + 1 end
    return n
  end)
  H.eq(false, ok, "o pcall tem de devolver false")
  H.eq("boom", err, "e a mensagem original")
end)

H.test("erro em __close chamado pelo C do <close> volta pelo pcall", function()
  -- `lj_state_close` roda no epilogo do bloco e chama o `__close`, que erra.
  local ok, err = pcall(function()
    local x <close> = setmetatable({}, {__close = function()
      error("boom", 0)
    end})
    return x ~= nil
  end)
  H.eq(false, ok, "o pcall tem de devolver false")
  H.eq("boom", err, "e a mensagem original")
end)

H.needs("table_unpack")

H.test("o estado continua usavel depois do desenrolar", function()
  -- A pilha do C e do Lua tem de voltar ao lugar: se o desenrolar deixasse
  -- sobra, o proximo erro seria um PANIC ou um resultado torto.
  for i = 1, 3 do
    local ok = pcall(table.unpack, erroring(), 1, 1)
    H.eq(false, ok, "iteracao " .. i)
  end
  local t = {}
  for i = 1, 10 do t[i] = i end
  local function sum(...)
    local s = 0
    for i = 1, select("#", ...) do s = s + select(i, ...) end
    return s
  end
  H.eq(55, sum(table.unpack(t, 1, 10)), "soma depois de tres desenrolares")
  H.eq(3, (function(x) return x + 1 end)(2), "funcao Lua ainda roda")
end)

H.needs()
