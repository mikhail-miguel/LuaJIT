-- Differential runner: the program from the #1562 report, run compiled and
-- interpreted in the same process, one digest per round.
--
-- DEBT-067 needs "300 rounds compiled against interpreted" as a floor that must
-- not move: the fix in the loop optimization is allowed to change *where* the
-- conversions are, never the numbers the program produces.
--
-- Usage: luajit test/tools/rounds.lua [--rounds N]

local rounds = 300
for i = 1, #arg do
  local n = arg[i]:match("^%-%-rounds=(%d+)$")
  if n then rounds = tonumber(n) end
end

local function allocate(needs, weights, food)
  local got, open = {}, {}
  for i = 1, #needs do got[i] = 0; open[#open + 1] = i end
  local left = food
  while #open > 0 and left > 1e-9 do
    local weighted = 0
    for _, i in ipairs(open) do weighted = weighted + needs[i] * weights[i] end
    if weighted <= 0 then break end
    local scale = left / weighted
    local still_open, filled = {}, false
    for _, i in ipairs(open) do
      if got[i] + needs[i] * weights[i] * scale >= needs[i] then
        left = left - (needs[i] - got[i]); got[i] = needs[i]; filled = true
      else
        still_open[#still_open + 1] = i
      end
    end
    if not filled then
      for _, i in ipairs(open) do
        got[i] = got[i] + needs[i] * weights[i] * scale
      end
      left = 0
    end
    open = still_open
  end
  return got
end

local function F(x) return (x + 0.5) - 0.5 end
local CALLS = {
  { { F(48) }, { 3 }, F(48) },
  { { 40.800000000000004 }, { 3 }, 40.800000000000004 },
  { { 60, F(51), F(24), F(9) }, { 3, 1, 1, 1 }, F(144) },
  { { 60, 60 }, { 1, 3 }, F(120) },
  { { 60, F(51), F(24), F(51), F(24) }, { 1, 1, 1, 1, 1 }, F(210) },
  { { F(51) }, { 3 }, F(51) },
  { { F(51), F(48), 60 }, { 3, 1, 1 }, F(159) },
  { { 40.800000000000004 }, { 3 }, 40.800000000000004 },
  { { 60, F(51), F(51), F(9), F(51) }, { 1, 1, 1, 1, 1 }, F(222) },
  { { 60, F(51), F(24) }, { 1, 1, 1 }, F(135) },
  { { F(48) }, { 3 }, F(48) },
  { { 60, F(51), F(48), F(48), F(48) }, { 3, 1, 1, 1, 1 }, F(255) },
  { { F(48), F(36), F(36), F(51) }, { 1, 1, 1, 1 }, F(171) },
  { { F(51), 60 }, { 1, 3 }, F(111) },
}

local function run(withjit)
  if jit then
    if withjit then jit.on() else jit.off() end
    jit.flush()
  end
  local out = {}
  for round = 1, rounds do
    local sum = 0
    for _, call in ipairs(CALLS) do
      local got = allocate(call[1], call[2], call[3])
      local s = 0
      for i = 1, #got do s = s + got[i] * 1000 end
      sum = sum + s
    end
    out[round] = sum
  end
  return out
end

local compiled = run(true)
local interpreted = run(false)
local bad = 0
for round = 1, rounds do
  if compiled[round] ~= interpreted[round] then
    bad = bad + 1
    if bad <= 5 then
      print(("diag: rodada %d compilado %d interpretado %d"):format(
        round, compiled[round], interpreted[round]))
    end
  end
end
if bad == 0 then
  print(("verdict: PASS  %d rodadas compilado == interpretado"):format(rounds))
else
  print(("verdict: FAIL  %d de %d rodadas divergem"):format(bad, rounds))
  os.exit(1)
end
