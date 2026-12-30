-- Sonda do convidado do s390x (item 12b): o que o porte de 2019 não sabe.
--
-- Sem stdout com buffer: uma sonda que derruba o processo tem de dizer onde
-- parou. Cada seção é independente e cada chamada de risco vai dentro de
-- pcall, para que a primeira linha ausente seja o diagnóstico.
--
-- Uso no CI: `diag.yml` com arch=s390x e script=test/tools/diag/s390x.lua.

io.stdout:setvbuf("no")

local function out(fmt, ...) print(string.format(fmt, ...)) end

out("version=%s arch=%s", jit.version, jit.arch)
local jon, joff = jit.status()
out("jit.status: on=%s off=%s", tostring(jon), tostring(joff))

-- Números: o s390x é big-endian, dual-number e 64 bits.
out("nummode: 1+1=%s %s; 2^31=%s %s; 2147483648==2^31 %s",
  tostring(1+1), type(1+1), tostring(2^31), type(2^31), tostring(2147483648 == 2^31))

-- floor/ceil devolvem número nas duas pontas; o sinal do zero é o que o
-- DEBT-054 mediu no arm64, e agora há um alvo big-endian para comparar.
local function f()
  local a = 1/math.floor(-0.0)
  local b = 1/math.ceil(-0.5)
  return a, b
end
local fa, fb = f()
out("floor/ceil: 1/floor(-0.0)=%s 1/ceil(-0.5)=%s (x64: -inf -inf)",
  tostring(fa), tostring(fb))
-- Bateria: modo de arredondamento errado aparece como inteiro errado; sinal de
-- zero perdido aparece só onde o resultado é zero.
out("floor: -1.5=%s -0.5=%s -0.0=%s 0.0=%s 0.5=%s 1.5=%s 2.0=%s",
  tostring(math.floor(-1.5)), tostring(math.floor(-0.5)),
  tostring(math.floor(-0.0)), tostring(math.floor(0.0)),
  tostring(math.floor(0.5)), tostring(math.floor(1.5)), tostring(math.floor(2.0)))
out("ceil:  -1.5=%s -0.5=%s -0.0=%s 0.0=%s 0.5=%s 1.5=%s 2.0=%s",
  tostring(math.ceil(-1.5)), tostring(math.ceil(-0.5)),
  tostring(math.ceil(-0.0)), tostring(math.ceil(0.0)),
  tostring(math.ceil(0.5)), tostring(math.ceil(1.5)), tostring(math.ceil(2.0)))
out("sinal do zero: 1/(-0.0)=%s 1/(0*-1)=%s 1/floor(-0.5)=%s",
  tostring(1/(-0.0)), tostring(1/(0*-1)), tostring(1/math.floor(-0.5)))

-- Divisão inteira (5.3): o handler do VM foi escrito nesta árvore.
out("idiv: 17//5=%s -17//5=%s 7//2=%s", tostring(17//5), tostring(-17//5), tostring(7//2))

-- <close>: o VM do porte não tinha BC_TBC nem o caminho de TBC no UCLO.
local log = {}
local function close_case()
  local a <close> = setmetatable({}, {__close = function() log[#log+1] = "a" end})
  local b <close> = setmetatable({}, {__close = function() log[#log+1] = "b" end})
  log[#log+1] = "body"
end
local ok1, err1 = pcall(close_case)
out("close block: ok=%s err=%s log=%s", tostring(ok1), tostring(err1), table.concat(log, ","))

log = {}
local ok2 = pcall(function()
  for i = 1, 2 do
    local t <close> = setmetatable({}, {__close = function() log[#log+1] = "i"..i end})
    log[#log+1] = "iter"..i
  end
end)
out("close loop: ok=%s log=%s", tostring(ok2), table.concat(log, ","))

-- Valor não-closável: levanta erro com o nome da variável (o BC_TBC passou o
-- índice do nome como campo D inteiro nesta árvore).
local ok3, err3 = pcall(function() local x <close> = 42 end)
out("close on a number: ok=%s err=%s", tostring(ok3), tostring(err3))
local ok4, err4 = pcall(function() local y <close> = setmetatable({}, {}) end)
out("close on a table with a metatable: ok=%s err=%s", tostring(ok4), tostring(err4))

-- FFI: ida (Lua -> C) e volta (C -> Lua). A volta é o que a sonda de ABI do CI
-- viu morrer depois das verificações escalares.
local ffi_ok, ffi = pcall(require, "ffi")
if not ffi_ok then
  out("ffi: ausente")
else
  out("ffi: abi64=%s abi_le=%s", tostring(ffi.abi("64bit")), tostring(ffi.abi("le")))
  ffi.cdef[[double fabs(double); void qsort(void *base, size_t nmemb, size_t size,
    int (*compar)(const void *, const void *));]]
  local lib = ffi.load("m")
  local call_ok, call_r = pcall(function() return lib.fabs(-5.5) end)
  out("ffi call: fabs(-5.5)=%s ok=%s", tostring(call_r), tostring(call_ok))

  -- O trampolim que transforma uma função Lua em ponteiro de função C é código
  -- de máquina escrito por arquitetura (lj_ccallback.c). Sem ele o cast falha
  -- com erro nomeado -- lacuna declarada no DEBT-065, não "too many callbacks".
  local cb_ok, cb = pcall(ffi.cast, "int (*)(int)", function(x) return x * 2 end)
  if not cb_ok then
    out("ffi callbacks: ausentes neste alvo -- %s", tostring(cb))
  else
    out("ffi callback cast: ok=%s %s", tostring(cb_ok), tostring(type(cb)))

    -- A chamada de volta de verdade: qsort é o caminho mais curto entre "há um
    -- ponteiro de função" e "o trampolim roda".
    local buf = ffi.new("int[4]", {4, 1, 3, 2})
    local calls = 0
    local cmp = ffi.cast("int (*)(const void *, const void *)", function(a, b)
      calls = calls + 1
      local x, y = ffi.cast("const int *", a)[0], ffi.cast("const int *", b)[0]
      if x < y then return -1 elseif x > y then return 1 else return 0 end
    end)
    local ok5, err5 = pcall(function()
      lib.qsort(buf, 4, ffi.sizeof("int"), cmp)
      return buf[0] * 1000 + buf[1] * 100 + buf[2] * 10 + buf[3]
    end)
    out("ffi callback qsort: ok=%s err=%s calls=%d (esperado 1234)",
      tostring(ok5), tostring(err5), calls)

    -- O callback com dez inteiros long, que é o que morreu no CI.
    local cb10 = ffi.cast(
      "long (*)(long,long,long,long,long,long,long,long,long,long)",
      function(a, b, c, d, e, g, h, i, j, k)
        return a + 2*b + 3*c + 4*d + 5*e + 6*g + 7*h + 8*i + 9*j + 10*k
      end)
    local ok6, r6 = pcall(cb10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10)
    out("ffi callback 10 ints direto: ok=%s r=%s (esperado 385)",
      tostring(ok6), tostring(r6))
  end
end

-- Metatabelas do fork: as quatro superfícies que o VM do alvo tem de rotear
-- (BC_LEN, pairado por lj_meta_len; as fast functions pairs/ipairs; e o
-- ipairs_aux). Cada linha aqui é uma medida de antes-e-depois do item 12b.
local t = setmetatable({1, 20}, {__index = function(_, k)
  if k <= 5 then return k * 10 end
end})
local acc = {}
for i, v in ipairs(t) do acc[#acc+1] = i .. "=" .. tostring(v) end
out("ipairs[__index function] -> %s", table.concat(acc, " "))
out("__len: %s (esperado 7)", tostring(#setmetatable({}, {__len = function() return 7 end})))
out("__len em laço quente: %s", (function()
  local t = setmetatable({}, {__len = function() return 3 end})
  local last
  for _ = 1, 200 do last = #t end
  return tostring(last)
end)())

local pairs_acc = {}
for k in pairs(setmetatable({}, {__pairs = function(self)
  local n = 0
  return function() n = n + 1 if n <= 2 then return n end end, self, nil
end})) do pairs_acc[#pairs_acc+1] = tostring(k) end
out("__pairs: %s (esperado 1 2)", table.concat(pairs_acc, " "))

local ipairs_acc = {}
for k in ipairs(setmetatable({}, {__ipairs = function(self)
  local n = 0
  return function() n = n + 1 if n <= 2 then return n, n * 10 end end, self, 0
end})) do ipairs_acc[#ipairs_acc+1] = tostring(k) end
out("__ipairs: %s (esperado 1 2)", table.concat(ipairs_acc, " "))

-- Final: se esta linha não aparecer, o que morreu foi o que veio antes.
out("fim")
