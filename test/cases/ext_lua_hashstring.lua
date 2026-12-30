-- `lua_hashstring()` e `lua_hash()`: as duas funções C que o item 9 da fila do
-- inventário de forks traz (tarantool/luajit `b8587faf`).
--
-- São API C, então o caso as exercita por FFI, no molde do `54_resetthread.lua`:
-- um `lua_State` novo por teste, criado com `luaL_newstate()`, para não depender
-- do estado da suíte. Se a construção não exportar os símbolos, o arquivo não
-- falha: os testes viram pulo declarado (`H.test_if`).
--
-- `lua_hash()` é a função **sem semente**: os valores abaixo vêm da sonda
-- `test/tools/refprobe/lua_hashstring.c` compilada contra as duas árvores, e são
-- idênticos lá e aqui (seção 1 da sonda). É a prova de que o algoritmo portado é
-- o da origem.
--
-- `lua_hashstring()` devolve o hash que **esta** árvore usa para a string na
-- tabela de strings. Aqui esse hash é chaveado (LUAJIT_SECURITY_STRHASH e a
-- semente do `global_State`), então os valores não são comparáveis com os da
-- origem nem entre dois `lua_State` do mesmo processo — a divergência está na
-- ADR-048 e nas seções 2 e 3 da sonda. O que se fixa aqui são as propriedades: o
-- hash é o mesmo para a mesma string, é estável, muda de estado para estado e
-- **não** é o de `lua_hash`.

local H = require "harness"

local ok, ffi = pcall(require, "ffi")
local have = false
if ok then
  ok = pcall(ffi.cdef, [[
    typedef struct lua_State lua_State;
    lua_State *luaL_newstate(void);
    void lua_close(lua_State *L);
    void lua_pushlstring(lua_State *L, const char *s, size_t len);
    void lua_settop(lua_State *L, int idx);
    int lua_gettop(lua_State *L);
    unsigned int lua_hashstring(lua_State *L, int idx);
    unsigned int lua_hash(const char *str, unsigned int len);
  ]])
  have = ok and pcall(function() return ffi.C.lua_hashstring end) and
         pcall(function() return ffi.C.lua_hash end)
end

-- Entradas fixas da sonda: vazia, curtas, no limite de 4 bytes, médias, longas,
-- com NUL embutido e com byte alto.
local STRINGS = {
  { "", 0 }, { "a", 1 }, { "b", 1 }, { "ab", 2 }, { "abc", 3 }, { "abcd", 4 },
  { "abcde", 5 }, { "abcdef", 6 }, { "abcdefgh", 8 }, { "abcdefghi", 9 },
  { "abcdefghij", 10 }, { "abcdefghijk", 11 }, { "abcdefghijkl", 12 },
  { "abcdefghijklm", 13 },
  { ("0123456789"):rep(4), 40 },
  { ("0123456789"):rep(4) .. "0", 41 },
  { ("a"):rep(68), 68 },
  { "a\0b", 3 }, { "a\0b\0c", 5 }, { "\0", 1 },
  { "\255\254\253\252", 4 }, { "\128\129\130\131\132", 5 },
  { "The quick brown fox jumps over the lazy dog", 43 },
  { "x", 1 },
}

-- Saída da seção 1 da sonda, idêntica nas duas árvores.
local HASH = { 0x00000000, 0x20e3223e, 0x649126c8, 0x6c811ed5, 0x6c811ed5, 0x019d8126, 0xb84dcfae, 0xca1f489f, 0xf6f97485, 0xad89c51e, 0x043b7c40, 0xf7fb67e1, 0xd8e8eb43, 0x486e300a, 0x66dedf3d, 0x68cd58e6, 0x78c4890a, 0xffec0075, 0xf88c466a, 0x03edfc11, 0xd3f0ac95, 0x7f08c973, 0xe2143f21, 0xd9bd3221 }

local function hash(s, len)
  return ffi.C.lua_hash(s, len)
end

H.test_if(have, "lua_hash reproduz os valores da origem", function()
  H.eq(#STRINGS, #HASH, "uma expectativa por entrada")
  for i = 1, #STRINGS do
    local s, len = STRINGS[i][1], STRINGS[i][2]
    H.eq(HASH[i], hash(s, len), "entrada " .. i)
  end
end)

H.test_if(have, "lua_hash da string vazia e zero", function()
  H.eq(0, hash("", 0))
end)

H.test_if(have, "lua_hash e funcao dos bytes, nao do endereco", function()
  local a = ("abcdef"):sub(1, 3) .. ("x"):sub(2)  -- "abc"
  H.eq(hash("abc", 3), hash(a, #a), "mesma sequencia em buffers diferentes")
  H.neq(hash("abc", 3), hash("abd", 3), "um byte de diferenca muda o hash")
end)

-- Abre um estado novo com as strings empilhadas na ordem de STRINGS.
local function new_state()
  local L = ffi.C.luaL_newstate()
  for i = 1, #STRINGS do
    ffi.C.lua_pushlstring(L, STRINGS[i][1], STRINGS[i][2])
  end
  return L
end

-- Índice na pilha da entrada i (positivo, a partir da base).
local function at(i) return i end

H.test_if(have, "lua_hashstring e estavel e igual para a mesma string", function()
  local L = new_state()
  for i = 1, #STRINGS do
    local h = ffi.C.lua_hashstring(L, at(i))
    H.eq(h, ffi.C.lua_hashstring(L, at(i)), "estavel: entrada " .. i)
    H.eq(h, ffi.C.lua_hashstring(L, at(i) - #STRINGS - 1),
      "indice negativo: entrada " .. i)
  end
  H.eq(#STRINGS, ffi.C.lua_gettop(L))
  ffi.C.lua_close(L)
end)

H.test_if(have, "a string vazia tem hash zero", function()
  local L = new_state()
  H.eq(0, ffi.C.lua_hashstring(L, at(1)))
  ffi.C.lua_close(L)
end)

H.test_if(have, "strings diferentes tem hashes diferentes", function()
  local L = new_state()
  local seen, dup = {}, 0
  for i = 1, #STRINGS do
    local h = ffi.C.lua_hashstring(L, at(i))
    if seen[h] then dup = dup + 1 end
    seen[h] = true
  end
  -- A origem tem exatamente uma colisao neste conjunto ("ab" e "abc", que o
  -- hash esparso de menos de 4 bytes iguala). Aqui a semente entra na conta,
  -- então o caso aceita no maximo uma colisao em vez de fixar qual.
  H.ok(dup <= 1, "colisoes: " .. dup)
  ffi.C.lua_close(L)
end)

H.test_if(have, "o hash e chaveado: dois estados dao hashes diferentes", function()
  local A, B = new_state(), new_state()
  local diff = 0
  for i = 2, #STRINGS do
    if ffi.C.lua_hashstring(A, at(i)) ~= ffi.C.lua_hashstring(B, at(i)) then
      diff = diff + 1
    end
  end
  H.ok(diff > 0, "alguma entrada difere entre os dois estados: " .. diff)
  ffi.C.lua_close(A)
  ffi.C.lua_close(B)
end)

H.test_if(have, "lua_hashstring nao e lua_hash nesta arvore (ADR-048)", function()
  local L = new_state()
  local diff = 0
  for i = 2, #STRINGS do
    if ffi.C.lua_hashstring(L, at(i)) ~= hash(STRINGS[i][1], STRINGS[i][2]) then
      diff = diff + 1
    end
  end
  H.ok(diff > 0, "alguma entrada difere de lua_hash: " .. diff)
  ffi.C.lua_close(L)
end)
