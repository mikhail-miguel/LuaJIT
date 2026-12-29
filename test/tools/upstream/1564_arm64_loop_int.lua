-- Upstream issue #1564, "ARM64: incorrect code for integer arithmetic inside of
-- loops".
--
-- With 14 integer locals updated in a loop (register pressure), the compiled
-- code returned a value the interpreter does not: 1360457 against 2042242.
-- Commenting out v14 made the difference go away, which points at the register
-- allocation of the loop body, not at the arithmetic.
--
-- The probe runs the same function with the JIT off and on, in the same process,
-- and compares. It is gated to arm64 because that is where it was reported;
-- elsewhere the numbers agree and the probe would only be a repeat of the
-- interpreter.

if jit.arch ~= "arm64" then
  print("verdict: SKIP  o relato é do arm64; aqui jit.arch = " .. tostring(jit.arch))
  return
end

local function f()
  local v1,v2,v3,v5,v6,v7,v8,v9,v10,v11,v12,v13,v14 = 1,2,3,5,6,7,8,9,10,11,12,13,14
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

jit.off(f)
local interpreted = f()
jit.on(f)
local compiled = f()

if compiled == interpreted then
  print("verdict: PASS  compilado " .. compiled .. " == interpretado " .. interpreted)
else
  print("verdict: FAIL  compilado " .. compiled .. " ~= interpretado " .. interpreted)
  os.exit(1)
end
