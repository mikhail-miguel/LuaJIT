-- Lua 5.3 bitwise operators -- stage 4a (LJ_53BITOPS, x64).
--
-- The rules depend on the build: with LUAJIT_ENABLE_LUA53BITOPS the operators
-- follow the 5.3 rules (fraction is an error, metamethods are called); without
-- it the 2.1 behaviour is kept and pinned here. The mode is detected from the
-- behaviour itself, so the same file runs in both builds and in both JIT modes
-- (the harness runs it with the JIT on and off).
--
-- Not covered here (declared in docs/compat/02-plan.md): 64-bit integers
-- (stage 4c), bitwise ops on cdata (unchanged), and the bit library (unchanged).

local H = require "harness"

local strict = not pcall(function() return 1.5 | 0 end)
local NOT_SET = {reason = "LUAJIT_ENABLE_LUA53BITOPS not set"}

H.test("2.1 bitops keep silent truncation without the 5.3 flag", function()
  if strict then return end
  H.eq(3, 7 & 3)
  H.eq(2, 1.5 | 0)  -- 2.1 rounds through bit.tobit; pinned, not endorsed
end)

H.test_if(strict, "5.3 bitops reject a fraction", function()
  H.err(function() return 1.5 | 0 end, "no integer representation")
  H.err(function() local x = 0.25 return x ~ 1 end, "no integer representation")
end, NOT_SET)

H.test_if(strict, "5.3 bitops reject integers outside int32 (stage 4a limit)", function()
  H.err(function() return 2^40 | 0 end, "32%-bit range")
end, NOT_SET)

H.test_if(strict, "5.3 bitops keep the integer results", function()
  H.eq(3, 7 & 3)
  H.eq(6, 5 ~ 3)
  H.eq(7, 5 | 2)
  H.eq(16, 1 << 4)
  H.eq(16, 256 >> 4)
  H.eq(-6, ~5)
end, NOT_SET)

H.test_if(strict, "5.3 bitops dispatch to __band/__bor/__bxor/__shl/__shr/__bnot", function()
  local log = {}
  local mt = {}
  for _, name in ipairs({"__band", "__bor", "__bxor", "__shl", "__shr", "__bnot"}) do
    mt[name] = function(a, b) log[#log+1] = name; return name end
  end
  local t = setmetatable({}, mt)
  H.eq("__band", t & 1)
  H.eq("__band", 1 & t)       -- second operand's metatable is also searched
  H.eq("__bor", t | 1)
  H.eq("__bxor", t ~ 1)
  H.eq("__shl", t << 1)
  H.eq("__shr", t >> 1)
  H.eq("__bnot", ~t)
  H.eq(7, #log)
end, NOT_SET)

H.test_if(strict, "5.3 bitops metamethod result survives a hot loop (JIT on and off)", function()
  local mt = {__band = function(a, b) return 41 end}
  local t = setmetatable({}, mt)
  local s = 0
  for i = 1, 200 do
    s = s + (i & 3)
    s = s + (t & i)
  end
  H.eq(200 * 41 + 300, s)
end, NOT_SET)

H.test_if(strict, "5.3 bitops with a table and no metamethod still error", function()
  H.err(function() return {} | 1 end, "arithmetic")
end, NOT_SET)

-- Stage 4b: the hot loop is recorded by the JIT (when it is on), and the trace
-- must raise the same error at the fraction as the interpreter does.
H.test_if(strict, "5.3 bitops in a hot loop: the fraction still raises (JIT on and off)", function()
  local function sum(n, frac)
    local s = 0
    for i = 1, n do
      local x = i
      if frac and i == n then x = 0.5 end
      s = s + (x & 3)
    end
    return s
  end
  for _ = 1, 100 do sum(300, false) end
  H.eq(300, sum(200, false))
  H.err(function() return sum(300, true) end, "no integer representation")
end, NOT_SET)

H.test_if(strict, "5.3 bitops constant fraction raises in a compiled loop", function()
  local function f(n)
    local s = 0
    for i = 1, n do s = s + (i & 1) + (1.5 | 0) end
    return s
  end
  H.err(function() return f(300) end, "no integer representation")
end, NOT_SET)
