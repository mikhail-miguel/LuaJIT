-- Regression (upstream #1564): an arm64 instruction must not materialise a
-- constant out of the register that the same instruction writes.
--
-- Where it broke: `emit_kdelta()` (src/lj_emit_arm64.h) materialises a constant
-- by deriving it from a *live* register that already holds another constant --
-- `add w23, w27, #1676` for 681472 out of 679796. That derivation is emitted
-- while the operands of the instruction are allocated, so it lands *after* the
-- instruction in execution order. In `asm_intop()` the destination is taken
-- first, and the very same register can then be handed to the constant operand
-- of that instruction: with 14 integer locals in a loop, v12 = 679796 - v7 got
-- `subs w27, w27, w23` (destination *and* left operand both in the register of
-- 679796) followed by `add w23, w27, #1676`, so the addend of v9 was derived
-- from a w27 the SUB had already overwritten with v12. v9 came out as 1360457
-- where the interpreter says 2042242, a difference of -681785.
--
-- The assembler now records the register each instruction writes
-- (ASMState.hazard, set in ra_dest()) and `emit_kdelta()` refuses to use it as
-- a base (ADR-057). The case is the reported program: the numbers only have to
-- put the allocator under pressure, and the assertion is the interpreter
-- against the compiled code, never a hard-coded result.

local H = require "harness"

local arm64 = jit.arch == "arm64"
local why = "o defeito é do back-end arm64; aqui jit.arch = " .. tostring(jit.arch)

local function f()
  local v1,v2,v3,v5,v6,v7,v8,v9,v10,v11,v12,v13,v14 =
    1,2,3,5,6,7,8,9,10,11,12,13,14
  for i = 1, 200 do
    v7 = v3 + 680572
    v5 = v6 + 680170
    v10 = v8 + 681863
    v14 = 681854 - v11
    v3 = 681788 - v7
    v8 = v2 + 681103
    v11 = v1 + 679702
    v12 = 679796 - v7
    v2 = 679669 - v2
    v7 = v13 + 679668
    v6 = 681828 - v9
    v1 = v1 + 679981
    v13 = v8 + 680503
    v9 = v8 + 681472
  end
  return v9
end

-- Same loop, all the locals out: says *which* value goes wrong when the
-- assertion fires. Returning one value is another way out of the loop and can
-- hide the difference on its own, so this is a locator, not the oracle.
local function g(n)
  local v1,v2,v3,v5,v6,v7,v8,v9,v10,v11,v12,v13,v14 =
    1,2,3,5,6,7,8,9,10,11,12,13,14
  for i = 1, n do
    v7 = v3 + 680572
    v5 = v6 + 680170
    v10 = v8 + 681863
    v14 = 681854 - v11
    v3 = 681788 - v7
    v8 = v2 + 681103
    v11 = v1 + 679702
    v12 = 679796 - v7
    v2 = 679669 - v2
    v7 = v13 + 679668
    v6 = 681828 - v9
    v1 = v1 + 679981
    v13 = v8 + 680503
    v9 = v8 + 681472
  end
  return v1, v2, v3, v5, v6, v7, v8, v9, v10, v11, v12, v13, v14
end

H.test_if(arm64, "arm64: laço com 14 inteiros compila o mesmo que interpreta", function()
  jit.off(f)
  local interpreted = f()
  jit.on(f)
  local compiled = f()
  H.eq(interpreted, compiled, "v9 compilado contra interpretado")
  H.eq(2042242, compiled, "valor do relato")
end, { reason = why })

H.test_if(arm64, "arm64: os 14 valores do laço batem um a um", function()
  jit.off(g)
  local slow = { g(200) }
  jit.on(g)
  local fast = { g(200) }
  for i = 1, #slow do
    H.eq(slow[i], fast[i], "valor " .. i .. " do laço")
  end
end, { reason = why })
