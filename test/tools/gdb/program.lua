-- Programa da sonda do `luajit-gdb.py` (item 10 da fila do inventário de
-- forks). Roda sob o gdb, que para em `os.clock` com o estado já montado:
-- os dois ponteiros de `thread.exdata` gravados, uma tabela com parte array e
-- parte hash, uma função Lua e uma variável `<close>` pendente na thread
-- principal. Tudo aqui é fixo de propósito: a saída do gdb é comparada com
-- `expected.txt`, então nada pode depender de tempo, caminho ou endereço.

local ffi = require "ffi"
local exdata = require "thread.exdata"
local exdata2 = require "thread.exdata2"

-- Valores pequenos e distintos, para sobreviverem à normalização de endereços
-- da sonda (que só troca ponteiros longos por ADDR).
exdata(ffi.cast("void *", 0x1234))
exdata2(ffi.cast("void *", 0x5678))

local tab = { 10, 20, 30, chave = "valor" }

local function soma(a, b)
  return a + b
end

local function corpo()
  local guarda <close> = setmetatable({}, { __close = function() end })
  -- O gdb para aqui: é a única função C chamada com o estado todo montado.
  return os.clock() >= 0 and guarda ~= nil
end

local ok = corpo()
print(ok, soma(2, 3), #tab, tab.chave, exdata() == ffi.cast("void *", 0x1234),
      exdata2() == ffi.cast("void *", 0x5678))
