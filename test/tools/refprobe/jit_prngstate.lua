-- Sonda: `jit.prngstate` — leitura e escrita do estado do PRNG do compilador.
--
-- Roda igual na origem (OpenResty LuaJIT) e neste fork; a saída é comparada
-- linha a linha. Como o estado inicial é semeado do sistema, a sonda só imprime
-- valores **depois** de fixar um estado conhecido; antes disso imprime apenas a
-- forma (tipo, tamanho, tipo dos elementos) e comparações booleanas.

local jit = require("jit")

local function shape(t)
  if type(t) ~= "table" then return "not a table: " .. type(t) end
  local kinds = {}
  for i = 1, #t do
    local v = t[i]
    if type(v) ~= kinds[#kinds] then kinds[#kinds+1] = type(v) end
  end
  return "#" .. #t .. " keys:" .. tostring(kinds[1]) .. " seq"
end

local function show(t)
  local out = {}
  if type(t) ~= "table" then return shape(t) end
  for i = 1, #t do out[i] = tostring(t[i]) end
  return "#" .. #t .. " [" .. table.concat(out, ",") .. "]"
end

local function err(fn)
  local ok, msg = pcall(fn)
  return tostring(ok) .. " " .. tostring(msg)
end

print("1 type: " .. type(jit.prngstate))

local first = jit.prngstate()
print("2 first: " .. shape(first))
print("2 empty check: " .. tostring(first == nil) .. " " ..
  tostring(first == jit.prngstate()) .. " (tabela nova a cada chamada)")

-- Fixa o estado: um inteiro vira u[0] e zera o resto.
local ret1 = jit.prngstate(1)
print("3 set(1) returns previous: " .. shape(ret1))
print("3 state after set(1): " .. show(jit.prngstate()))
print("3 read twice: " .. show(jit.prngstate()))

-- Par de 32 bits: metade baixa, metade alta.
jit.prngstate({2, 3})
print("4 set({2,3}): " .. show(jit.prngstate()))

-- Oito inteiros, um por palavra de 32 bits.
jit.prngstate({1, 2, 3, 4, 5, 6, 7, 8})
print("5 set(8 elements): " .. show(jit.prngstate()))

-- Tabela vazia zera tudo.
jit.prngstate({})
print("6 set({}): " .. show(jit.prngstate()))

-- `nil` lê sem escrever.
jit.prngstate(7)
local before = jit.prngstate(nil)
print("7 set(7) then get(nil): " .. show(before))
print("7 nil changes nothing: " .. show(jit.prngstate()))

-- Limite do que cabe: 2^32-1 entra, 2^32 não.
jit.prngstate(4294967295)
print("8 max uint32: " .. show(jit.prngstate()))
print("8 2^32: " .. err(function() return jit.prngstate(4294967296) end))
print("8 1.5: " .. err(function() return jit.prngstate(1.5) end))
print("8 string: " .. err(function() return jit.prngstate("x") end))
print("8 boolean: " .. err(function() return jit.prngstate(true) end))
print("8 9 elements: " .. err(function()
  return jit.prngstate({1, 2, 3, 4, 5, 6, 7, 8, 9})
end))
print("8 element 1.5: " .. err(function()
  return jit.prngstate({1, 2, 3.5})
end))
print("8 element string: " .. err(function()
  return jit.prngstate({1, 2, "x"})
end))

-- Um inteiro grande demais para 32 bits continua recusado.
print("9 2^31: " .. tostring(type(select(2, pcall(function() return jit.prngstate(2^31) end)))))
print("9 state after errors: " .. show(jit.prngstate()))
