-- math.random with the Lua 5.3 semantics -- stage 3b.
--
-- Two things changed in 5.3: the arguments of the integer forms must be whole
-- numbers, and an empty interval raises instead of returning a bogus value.
-- 5.3 also defines math.random(0) as "an integer with all bits random", which
-- 5.4 keeps as deprecated. All three are covered here.
--
-- The file also runs unchanged under a reference Lua 5.4.9 binary (ADR-011):
--   lua5.4 test/run.lua test/cases/53_math.lua

local H = require "harness"

-- Draw "count" values from fn and return them; also asserts that every value
-- is a whole number, which is what "integer semantics" means for a runtime
-- whose only numeric type is a double (ADR-002).
local function draw(count, fn)
  local values = {}
  for i = 1, count do
    local value = fn()
    H.eq("number", type(value), "value " .. i .. " is a number")
    if math.floor(value) ~= value then
      H.fail("value " .. i .. " is not a whole number: " .. tostring(value))
    end
    values[#values+1] = value
  end
  return values
end

H.test("53b: math.random() returns a float in [0,1)", function()
  math.randomseed(20250601)
  for i = 1, 200 do
    local value = math.random()
    H.ok(value >= 0 and value < 1, "draw " .. i .. " in range: " .. tostring(value))
  end
end)

H.test("53b: math.random(m) stays inside [1,m] and is a whole number", function()
  math.randomseed(11)
  local seen = {}
  for _, value in ipairs(draw(300, function() return math.random(6) end)) do
    H.ok(value >= 1 and value <= 6, "value in [1,6]: " .. tostring(value))
    seen[value] = true
  end
  for expected = 1, 6 do
    H.ok(seen[expected], "every value of a small range appears, missing " .. expected)
  end
  H.eq(1, math.random(1), "the only value of [1,1] is 1")
end)

H.test("53b: math.random(m,n) stays inside [m,n]", function()
  math.randomseed(12)
  for _, value in ipairs(draw(300, function() return math.random(-3, 3) end)) do
    H.ok(value >= -3 and value <= 3, "value in [-3,3]: " .. tostring(value))
  end
  H.eq(0, math.random(0, 0), "single-point interval")
  H.eq(-7, math.random(-7, -7))
end)

H.test("53b: an empty interval raises the reference error", function()
  H.err(function() return math.random(5, 1) end, "interval is empty")
  H.err(function() return math.random(1, -1) end, "interval is empty")
  H.err(function() return math.random(-3) end, "interval is empty")
  H.err(function() return math.random(0, -1) end, "interval is empty")
end)

H.test("53b: fractional arguments are refused, not rounded", function()
  H.err(function() return math.random(1.5) end, "number has no integer representation")
  H.err(function() return math.random(1, 2.5) end, "number has no integer representation")
  -- An integral float is not fractional and must be accepted.
  H.eq(2, math.random(2.0))
  H.eq(2, math.random(2, 2.0))
end)

H.test("53b: math.random(0) returns a value with all bits random", function()
  -- The reference returns a 64-bit integer; a double keeps 53 significant
  -- bits, which is the documented PARTIAL in the matrix. What is checked here
  -- is what both runtimes promise: a whole number, not stuck at a constant.
  math.randomseed(13)
  local seen = {}
  local distinct = 0
  for _, value in ipairs(draw(50, function() return math.random(0) end)) do
    if not seen[value] then
      seen[value] = true
      distinct = distinct + 1
    end
  end
  H.ok(distinct > 40, "draws are spread over a wide range, distinct = " .. distinct)
end)

H.test("53b: randomseed is deterministic and reproducible", function()
  math.randomseed(42)
  local first = {math.random(1000000), math.random(1000000), math.random()}
  math.randomseed(42)
  local second = {math.random(1000000), math.random(1000000), math.random()}
  H.eq(first[1], second[1], "first draw repeats")
  H.eq(first[2], second[2], "second draw repeats")
  H.eq(first[3], second[3], "float draw repeats")
end)

H.test("53b: randomseed accepts the two-seed form of Lua 5.4", function()
  -- 5.4 allows math.randomseed(x, y); 5.1 to 5.3 take a single value. Both
  -- must be accepted here, and a pair must be reproducible.
  H.noerr(function() math.randomseed(1, 2) end, "two seeds accepted")
  math.randomseed(1, 2)
  local first = math.random(1000000)
  math.randomseed(1, 2)
  H.eq(first, math.random(1000000), "same pair, same sequence")
  math.randomseed(1, 3)
  H.neq(first, math.random(1000000), "different second seed, different sequence")
end)

H.test("53b: randomseed with no argument does not raise", function()
  -- Falls back to the secure seed source; the value drawn afterwards is still
  -- a valid float. Nothing is compared, because it is not reproducible.
  H.noerr(function() math.randomseed() end)
  local value = math.random()
  H.ok(value >= 0 and value < 1)
end)
