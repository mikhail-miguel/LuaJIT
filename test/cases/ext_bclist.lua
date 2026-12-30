-- Listagem de bytecode: as constantes do `-bl` e a linha de origem do `-bL`.
--
-- Item 7 do §8 de `docs/inventory/forks.md`: são duas features da origem, o
-- dump das tabelas de constantes (9f6ec7f4) e a opção `L` (608553a7). Nenhuma
-- das duas toca a VM, o bytecode dumpado ou a semântica da linguagem: ficam em
-- `jit.bc`, em `jit.util.funcbc` e no `-b` do `jit.bcsave`. Por isso o registro
-- é o `01-inventory` (ferramenta, fora da matriz) e as notas da release
-- declaram que a etapa é só de ferramenta.
--
-- A codificação numérica das instruções não entra nas asserções: este fork
-- renumerou opcodes (BC_TBC, etapa 8) e o dump carrega versão própria desde a
-- etapa 4. O que a sonda diferencial contra a origem compara — e o que aqui se
-- fixa — é o texto: nome do opcode, as partes do modo, a linha e a aridade.

local H = require "harness"

local jbc = require("jit.bc")
local jutil = require("jit.util")

-- O runner é chamado como `<interp> test/run.lua <caso>`, então o binário
-- está em arg[-1]. Sem ele (cross-build sem emulador, por exemplo) os testes
-- que precisam de um processo filho não rodam.
local interpreter = arg and arg[-1]

-- Coletor: cada `write` do dump vira uma linha, sem tocar em arquivo.
local function collector()
  local lines = {}
  local out = {
    write = function(_, ...)
      lines[#lines+1] = (table.concat({...}):gsub("\n$", ""))
    end,
    close = function() end,
    flush = function() end,
  }
  return lines, out
end

-- Chunk com os três tipos de constante que a lista imprime: string curta,
-- string longa (truncada), proto e tabela.
local function chunk()
  local t = { 1, 2, 3 }
  local nome = "oi"
  local longa = "0123456789012345678901234567890123456789abcdef"
  local function inner(x) return x + t[1], nome, longa end
  return inner, t
end

local function dump_lines(all, lineinfo)
  local lines, out = collector()
  jbc.dump(chunk, out, all, lineinfo)
  return lines
end

local function find_line(lines, needle)
  for i, line in ipairs(lines) do
    if line:find(needle, 1, true) then return line, i end
  end
end

--------------------------------------------------------------------------
-- Constantes na lista de sempre
--------------------------------------------------------------------------

H.test("a lista de sempre traz KGC antes das instrucoes", function()
  -- Sem `all`: só o proto de cima, para "antes da primeira instrução" não
  -- comparar com as instruções de um filho, que é listado primeiro.
  local lines = dump_lines(false)
  H.ok(lines[1]:find("-- BYTECODE --", 1, true) == 1, "primeira linha: " .. lines[1])
  local _, kgc = find_line(lines, "KGC")
  local first_ins
  for i, line in ipairs(lines) do
    if line:match("^%d%d%d%d ") then first_ins = i break end
  end
  H.ok(kgc ~= nil, "lista tem KGC")
  H.ok(kgc < first_ins, "KGC vem antes da primeira instrucao")
end)

H.test("KGC descreve string, proto e tabela", function()
  local lines = dump_lines(true)
  H.ok(find_line(lines, 'KGC    1    "oi"') ~= nil, "string curta sai entre aspas")
  H.ok(find_line(lines, "KGC    0    table") ~= nil, "tabela sai como `table`")
  local proto = find_line(lines, "KGC    3    ")
  H.ok(proto ~= nil, "proto sai listado")
  H.ok(proto:match("ext_bclist%.lua:%d+$") ~= nil,
    "proto sai como fonte:linha: " .. tostring(proto))
end)

H.test("string longa e truncada com ~ e controle e escapado", function()
  local lines = dump_lines(true)
  local longa = find_line(lines, '"0123456789012345678901234567890123456789"~')
  H.ok(longa ~= nil, "40 caracteres e o sufixo ~")
  local function ctl()
    local s = "a\tb"
    return function() return s end
  end
  local cl, cout = collector()
  jbc.dump(ctl, cout, true)
  local text = table.concat(cl, "\n")
  H.ok(text:find('"a\\tb"', 1, true) ~= nil, "TAB vira \\t: " .. text)
end)

H.test("KN lista as constantes numericas a partir do indice 0", function()
  -- A tabela de números de um proto é indexada a partir de 0: é o que
  -- `jit.util.funck(fn, 0)` devolve e o que uma instrução `KNUM 0` referencia.
  -- A origem imprime a partir de 1 e omite essa constante; aqui a lista começa
  -- em 0 (ADR-047, divergência declarada, com a linha correspondente na sonda
  -- `test/tools/refprobe/bclist.lua`).
  local function numeros()
    return 2^40, 1e300
  end
  H.eq(2^40, jutil.funck(numeros, 0), "primeira constante no indice 0")
  H.eq(1e300, jutil.funck(numeros, 1), "segunda constante no indice 1")
  local lines, out = collector()
  jbc.dump(numeros, out, true)
  local kn = {}
  for _, line in ipairs(lines) do
    local n, v = line:match("^KN%s+(%d+)%s+(.+)$")
    if n then kn[#kn+1] = { tonumber(n), tonumber(v) } end
  end
  H.eq(2, #kn, "a lista imprime as duas constantes")
  H.eq(0, kn[1][1], "indice 0")
  H.eq(2^40, kn[1][2], "valor do indice 0")
  H.eq(1, kn[2][1], "indice 1")
  H.eq(1e300, kn[2][2], "valor do indice 1")
end)


--------------------------------------------------------------------------
-- Linha de origem: jit.bc.dump e jit.util.funcbc
--------------------------------------------------------------------------

H.test("a lista sem lineinfo nao traz o numero da linha", function()
  for _, line in ipairs(dump_lines(true)) do
    H.ok(line:match("^%d%d%d%d %s+%[%d+%]") == nil, "sem [linha]: " .. line)
  end
end)

H.test("a lista com lineinfo traz a linha de cada instrucao", function()
  -- Sem `all`: só o proto de cima, para o `pc` da lista ser o mesmo `pc` que
  -- se passa a `funcbc` (nos filhos a numeração recomeça em 1).
  local lines = dump_lines(false, true)
  local seen = 0
  for _, line in ipairs(lines) do
    local pc, l = line:match("^(%d%d%d%d) %s+%[(%d+)%]")
    if pc then
      seen = seen + 1
      local _, _, want = jutil.funcbc(chunk, tonumber(pc), 1)
      H.eq(want, tonumber(l), "linha da instrucao " .. pc)
    end
  end
  -- O numero de instrucoes do proto de cima, contado por `funcbc`.
  local want = 0
  while jutil.funcbc(chunk, want+1) ~= nil do want = want + 1 end
  H.eq(want, seen, "a lista com lineinfo cobre todas as instrucoes")
end)

H.test("funcbc: dois valores sem lineinfo, tres com ele", function()
  local pc = 1
  H.eq(2, select("#", jutil.funcbc(chunk, pc)), "aridade sem o argumento")
  H.eq(3, select("#", jutil.funcbc(chunk, pc, 1)), "aridade com 1")
  H.eq(2, select("#", jutil.funcbc(chunk, pc, 0)), "aridade com 0 explicito")
  local ins, m, l = jutil.funcbc(chunk, pc, 1)
  H.eq(ins, select(1, jutil.funcbc(chunk, pc)), "ins independe do argumento")
  H.eq(m, select(2, jutil.funcbc(chunk, pc)), "modo independe do argumento")
  H.eq("number", type(l), "linha e numero")
  H.ok(l >= 1, "linha dentro do chunk: " .. tostring(l))
end)

H.test("funcbc: pc fora do proto devolve zero valores", function()
  H.eq(0, select("#", jutil.funcbc(chunk, 1000)), "sem o argumento")
  H.eq(0, select("#", jutil.funcbc(chunk, 1000, 1)), "com lineinfo")
end)

--------------------------------------------------------------------------
-- A opcao na linha de comando
--------------------------------------------------------------------------

-- Roda `luajit <flags> <input>` e devolve a saida, ou nil sem interpretador.
local function run_cli(flags, input)
  if not interpreter then return nil end
  local tmp = os.tmpname()
  if jit and jit.os == "Windows" then
    -- The input is either a path created by the caller or the empty argument
    -- used to check usage. Quote that path, never a Lua source string.
    local input_arg = input == "" and "" or ' "' .. input .. '"'
    local cmd = string.format('"%s" %s%s >"%s" 2>&1', interpreter, flags,
      input_arg, tmp)
    local ok = os.execute(cmd)
    if ok ~= true and ok ~= 0 then return nil end
    local file = io.open(tmp, "r")
    if not file then return nil end
    local text = file:read("*a")
    file:close(); os.remove(tmp)
    return text
  end
  local ok = os.execute(string.format("%s %s %s >%s 2>&1", interpreter, flags,
    input, tmp))
  if ok ~= true and ok ~= 0 then return nil end
  local file = io.open(tmp, "r")
  if not file then return nil end
  local text = file:read("*a")
  file:close()
  os.remove(tmp)
  return text
end

H.test("a linha de comando aceita -bl e -bL", function()
  local tmp = os.tmpname() .. ".lua"
  local file = assert(io.open(tmp, "w"))
  file:write("local t = { 1, 2, 3, nome = 'oi' }\n",
    "local function f(x) return x + t[1], 's' end\n",
    "for i = 1, 3 do t[i] = f(i) end\n",
    "return f\n")
  file:close()
  local bl = run_cli("-bl", tmp)
  local bL = run_cli("-bL", tmp)
  os.remove(tmp)
  if bl == nil or bL == nil then return end  -- sem interpretador para gerar filho
  H.ok(bl:find("KGC", 1, true) ~= nil, "-bl lista as constantes")
  H.ok(bl:find("%[%d+%]") == nil, "-bl nao traz linha")
  H.ok(bL:find("KGC", 1, true) ~= nil, "-bL tambem lista as constantes")
  H.ok(bL:find("%[%d+%]") ~= nil, "-bL traz a linha")
  H.ok(bL:find("0001%s+%[4%]") ~= nil, "primeira instrucao na linha 4: " .. bL)
end)

H.test("a linha de comando recusa -bl sem entrada", function()
  local text = run_cli("-bl", "")
  if text == nil then return end
  H.ok(text:find("-L", 1, true) ~= nil, "o uso anuncia a opcao L: " .. text)
end)
