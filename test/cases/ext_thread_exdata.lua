-- `thread.exdata` e `thread.exdata2`: os dois ponteiros opacos por thread que o
-- item 11 da fila do inventário de forks traz, mais a API C correspondente
-- (`lua_setexdata`/`lua_getexdata` e `lua_setexdata2`/`lua_getexdata2`).
--
-- Item 11 do §8 de `docs/inventory/forks.md`. É extensão de fork — o Lua de
-- referência não tem `thread` —, então fica fora da matriz (ADR-046) e o
-- registro é o `01-inventory.md`, a etapa de `03-state.md` e a nota da release.
-- A origem é `openresty/luajit2` `c844a613` para `thread.exdata` e `341aded9`
-- para `thread.exdata2`, com o contrato fixado pela sonda
-- `test/tools/refprobe/thread_exdata.c` (C API) e pelos scripts usados no
-- confronto com as árvores de origem compiladas (`/tmp/orig11` e
-- `/tmp/orig11b`), cuja saída é idêntica à desta árvore.
--
-- O contrato observável:
--   * `require "thread.exdata"` devolve uma função que, sem argumento, lê o
--     ponteiro da thread corrente como `cdata<void *>` e, com argumento, grava
--     o ponteiro que estiver no **conteúdo** de um cdata e não devolve nada;
--   * o estado novo nasce com os dois ponteiros nulos;
--   * a corrotina herdada copia o ponteiro da thread que a criou — herda o
--     valor, mas tem campo próprio: gravar de um lado não muda o outro;
--   * `exdata` e `exdata2` são campos separados;
--   * sem o módulo `ffi` carregado, a leitura falha com "ffi module not loaded
--     (yet)" (o `thread.exdata` em si carrega, porque quem cria o `CTState` é o
--     `require "ffi"`);
--   * argumento que não é cdata é erro nomeado.
--
-- A leitura é compilável no traço (`IR_LREF IRT_THREAD` → `IR_FLOAD
-- IRFL_THREAD_EXDATA` → `IR_CNEWI`); a escrita cai em `recff_nyiu`. O caso
-- confere o lado observável disso: sob JIT, o laço quente continua lendo o
-- ponteiro certo, e não um valor congelado no momento da gravação do traço.
-- Os dois ponteiros são zerados no fim para não deixar estado na suíte.

local H = require "harness"

local ffi = require "ffi"

-- Símbolos da API C usados pelo teste do estado sem `ffi` (abaixo).
ffi.cdef [[
  typedef struct lua_State lua_State;
  lua_State *luaL_newstate(void);
  void luaL_openlibs(lua_State *L);
  int luaL_loadstring(lua_State *L, const char *s);
  int lua_pcall(lua_State *L, int nargs, int nresults, int errfunc);
  const char *lua_tolstring(lua_State *L, int idx, unsigned long *len);
  void lua_close(lua_State *L);
]]

local exdata = require "thread.exdata"
local exdata2 = require "thread.exdata2"

local jit = nil
do
  local ok, j = pcall(require, "jit")
  if ok then jit = j end
end

-- `jit.status()` é falso também com o JIT desligado (modo `off` do runner). Quem
-- separa os dois é `jit.on()`, que a construção sem JIT recusa.
local has_jit = false
if jit then
  local was_on = jit.status()
  has_jit = pcall(jit.on)
  if has_jit and not was_on then jit.off() end
end

-- Ponteiro nulo: `ffi.cast` de `nil` produz um `void *` com conteúdo zero, que é
-- o que a gravação devolve ao campo.
local NULL = ffi.cast("void *", nil)

-- Valores que cabem em 32 bits: `uintptr_t` tem a largura de ponteiro, e as
-- asserções têm de valer também nas construções de 32 bits (arm).
local function ptr(n)
  return ffi.cast("void *", ffi.new("uintptr_t", n))
end

local function reset()
  exdata(NULL)
  exdata2(NULL)
end

reset()

H.test("thread.exdata e thread.exdata2 sao funcoes", function()
  H.eq("function", type(exdata))
  H.eq("function", type(exdata2))
end)

H.test("a leitura devolve cdata<void *> e o estado novo e nulo", function()
  H.eq("cdata", type(exdata()))
  H.eq("cdata", type(exdata2()))
  H.eq("cdata<void *>", tostring(NULL):gsub(":.*", ""))
  H.eq(NULL, exdata(), "exdata zerado")
  H.eq(NULL, exdata2(), "exdata2 zerado")
end)

H.test("ida e volta pela biblioteca Lua", function()
  local u = ptr(0x7eadbeef)
  exdata(u)
  H.eq(u, exdata(), "o que entrou e o que saiu")
  local v = ptr(0x0badc0de)
  exdata2(v)
  H.eq(v, exdata2())
  H.eq(u, exdata(), "gravar o segundo nao mexe no primeiro")
  reset()
  H.eq(NULL, exdata())
  H.eq(NULL, exdata2())
end)

H.test("a gravacao nao devolve valor e a leitura devolve um", function()
  H.eq(0, select("#", exdata(ptr(1))), "gravacao: zero resultados")
  H.eq(1, select("#", exdata()), "leitura: um resultado")
  H.eq(0, select("#", exdata2(ptr(2))))
  H.eq(1, select("#", exdata2()))
  reset()
end)

H.test("exdata e exdata2 sao campos independentes", function()
  local a, b = ptr(0x11111111), ptr(0x22222222)
  exdata(a)
  exdata2(b)
  H.eq(a, exdata())
  H.eq(b, exdata2())
  -- Trocar um pelo outro: se os campos fossem o mesmo, a troca daria iguais.
  exdata(exdata2())
  exdata2(a)
  H.eq(b, exdata())
  H.eq(a, exdata2())
  reset()
end)

H.test("a corrotina herda o ponteiro da thread que a criou", function()
  local u, v = ptr(0xdeadbeef), ptr(0xcafebabe)
  exdata(u)
  exdata2(v)
  local co = coroutine.create(function()
    coroutine.yield(exdata(), exdata2())
  end)
  local ok, got1, got2 = coroutine.resume(co)
  H.ok(ok, "a corrotina rodou")
  H.eq(u, got1, "exdata herdado")
  H.eq(v, got2, "exdata2 herdado")
  reset()
end)

H.test("herdar e copiar: gravar de um lado nao muda o outro", function()
  local a, b = ptr(0x12345678), ptr(0x23456789)
  exdata(a)
  local co = coroutine.create(function()
    exdata(b)            -- grava no campo do filho
    coroutine.yield(exdata())
    coroutine.yield(exdata())  -- segunda leitura, depois de o pai gravar
  end)
  local ok, seen = coroutine.resume(co)
  H.ok(ok)
  H.eq(b, seen, "o filho ve a propria gravacao")
  H.eq(a, exdata(), "o pai ficou com o valor dele")
  -- E o contrário: o pai grava depois de o filho ter o seu.
  exdata(ptr(0x3456789a))
  local ok2, seen2 = coroutine.resume(co)
  H.ok(ok2)
  H.eq(b, seen2, "o filho continua com o valor dele")
  reset()
end)

H.test("argumento que nao e cdata e erro nomeado", function()
  H.err(function() exdata(42) end, "cdata expected, got number", "numero")
  H.err(function() exdata("x") end, "cdata expected, got string", "string")
  H.err(function() exdata({}) end, "cdata expected, got table", "tabela")
  H.err(function() exdata(true) end, "cdata expected, got boolean", "boolean")
  H.err(function() exdata2(42) end, "cdata expected, got number", "exdata2")
  H.err(function() exdata(nil) end, "cdata expected, got nil", "nil")
  reset()
  H.eq(NULL, exdata(), "o erro nao mexeu no campo")
end)

-- Este caso cria um segundo lua_State a partir do C do proprio binario, e um
-- binario estatico nao exporta os seus simbolos para o dlsym.
H.needs("exe_symbols")

H.test("sem ffi carregado a leitura e erro nomeado", function()
  -- Estado novo: `luaL_openlibs` registra `thread.exdata`, mas o `CTState` só
  -- nasce no `require "ffi"`, que este chunk não faz.
  local L = ffi.C.luaL_newstate()
  ffi.C.luaL_openlibs(L)
  local chunk = "local ex = require 'thread.exdata'\n"
             .. "print(tostring(ex()))\n"
  local st = ffi.C.luaL_loadstring(L, chunk)
  if st == 0 then st = ffi.C.lua_pcall(L, 0, 0, 0) end
  H.neq(0, st, "o chunk tem de falhar")
  local msg = ffi.string(ffi.C.lua_tolstring(L, -1, nil))
  H.ok(msg:find("ffi module not loaded (yet)", 1, true) ~= nil,
    "mensagem: " .. msg)
  ffi.C.lua_close(L)
end)

H.needs()

H.test("sob JIT a leitura compilada ve o valor atual", function()
  if not has_jit then return end
  local was_on = jit.status()
  jit.on()
  jit.opt.start("minstitch=100000", "hotloop=2")
  local traced = 0
  local hook = function() traced = traced + 1 end
  jit.attach(hook, "trace")
  local a, b = ptr(0x0a0a0a0a), ptr(0x0b0b0b0b)
  exdata(a)
  local wrong = 0
  for i = 1, 50 do
    if i == 26 then exdata(b) end  -- troca no meio do laço quente
    local want = (i < 26) and a or b
    local q = exdata()
    if q ~= ffi.cast("void *", want) then wrong = wrong + 1 end
  end
  jit.attach(function() end, "trace")  -- desanexa
  H.ok(traced > 0, "o laço de leitura compilou (" .. traced .. " traces)")
  H.eq(0, wrong, "todas as leituras viram o ponteiro do momento")
  exdata2(a)
  local wrong2 = 0
  for i = 1, 50 do
    local q = exdata2()
    if q ~= ffi.cast("void *", a) then wrong2 = wrong2 + 1 end
  end
  H.eq(0, wrong2, "exdata2 compilado tambem")
  reset()
  if not was_on then jit.off() end  -- devolve o modo em que a suíte rodava
end)

reset()
