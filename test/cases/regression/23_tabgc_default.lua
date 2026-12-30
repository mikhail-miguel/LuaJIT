-- O default de __gc em tabelas (DEBT-033/DEBT-078) tem de valer em toda
-- arquitetura da suite, nao so' no probe de x86-64/arm64: ordem inversa de
-- finalizacao e o laco quente que registra a metatabela no recorder.
local H = require "harness"
H.needs("tabgc")
H.test("__gc em tabelas: default da build e laco quente", function()

local order = {}
local mt = {__gc = function(t) order[#order+1] = t.id end}
do
  local a, b, c = {}, {}, {}
  a.id, b.id, c.id = 1, 2, 3
  setmetatable(a, mt)
  setmetatable(b, mt)
  setmetatable(c, mt)
end
collectgarbage("collect")
collectgarbage("collect")
assert(table.concat(order) == "321", table.concat(order))

local seen = {}
local hot = {__gc = function(t) seen[t.id] = (seen[t.id] or 0) + 1 end}
local function produce()
  for i = 1, 100 do setmetatable({id = i}, hot) end
end
local traced = false
local function trace(event, id, fn)
  if event == "stop" and fn == produce then traced = true end
end
local on = jit.status()
if on then
  jit.flush()
  jit.opt.start("hotloop=1")
  jit.attach(trace, "trace")
end
produce()
if on then
  jit.attach(trace)
  assert(traced, "producer trace did not compile")
end
collectgarbage("collect")
collectgarbage("collect")
for i = 1, 100 do assert(seen[i] == 1, i) end

-- O modo léxico não desliga nem dupla a finalização da tabela: o chunk E
-- lê a tabela pelo ambiente e o __gc continua sendo o default da build.
local lexical_closed = 0
do
  local lexical_env = {obj = setmetatable({}, {__gc = function()
    lexical_closed = lexical_closed + 1
  end})}
  local lexical_chunk = assert(load("return obj", "=tabgc-env", "tE", lexical_env))
  local lexical_value = lexical_chunk()
  assert(lexical_value == lexical_env.obj)
  lexical_env.obj = nil
  lexical_value = nil
  lexical_chunk = nil
end
collectgarbage("collect")
collectgarbage("collect")
assert(lexical_closed == 1, "lexical environment changed __gc: " .. lexical_closed)

end)
H.needs()
