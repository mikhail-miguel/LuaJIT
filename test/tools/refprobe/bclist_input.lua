-- Entrada da sonda de `-bl`/`-bL`: um chunk pequeno com os três tipos de
-- constante que a listagem imprime (string, proto e tabela) e um laço.
local t = { 1, 2, 3, nome = "oi" }
local function f(x) return x + t[1], "s" end
for i = 1, 3 do t[i] = f(i) end
return f
