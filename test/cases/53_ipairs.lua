-- ipairs() and __index (5.3).
--
-- The four cases the closing condition of DEBT-005 names come first, in order:
-- a table with __index, an empty metatable, an __index that answers nil in the
-- middle, and a table without a metatable. The rest of the file pins what the
-- reference does around them.
--
-- Reference measured on lua5.3.6 and lua5.4.8 (identical answers):
--
--   __index function      {1} with k<=3 -> k*10          1=1 2=20 3=30
--   __index table         {1} with [2],[3]               1=1 2=two 3=three
--   empty metatable       {1,2}                          1=1 2=2
--   nil in the middle     {[1]=1,[3]=3}, __index -> k    1=1
--   no metatable          {10,20,30} / {10,nil,30}       3 items / 1 item
--
-- Before this, the iterator answered nil at the first raw hole in every table,
-- so the first two cases iterated once (the raw value) and __index was never
-- called at all.

local H = require "harness"

-- Collect the pairs of an ipairs loop as "i=v" strings.
local function walk(t)
  local acc = {}
  for i, v in ipairs(t) do acc[#acc+1] = i .. "=" .. tostring(v) end
  return table.concat(acc, " ")
end

H.test("ipairs: a table with an __index function", function()
  -- Case 1 of DEBT-005.
  local t = setmetatable({1}, {__index = function(_, k) return k <= 3 and k * 10 or nil end})
  H.eq("1=1 2=20 3=30", walk(t))
end)

H.test("ipairs: a table with an __index table", function()
  -- Case 1 again, with the other kind of __index.
  local t = setmetatable({1}, {__index = {[2] = "two", [3] = "three"}})
  H.eq("1=1 2=two 3=three", walk(t))
end)

H.test("ipairs: an empty metatable changes nothing", function()
  -- Case 2 of DEBT-005: no __index, so the loop stops at the first hole.
  H.eq("1=1 2=2", walk(setmetatable({1, 2}, {})))
  H.eq("1=1", walk(setmetatable({1, nil, 3}, {__name = "unrelated"})))
end)

H.test("ipairs: an __index that answers nil in the middle stops there", function()
  -- Case 3 of DEBT-005: the nil ends the loop, it does not skip to index 3.
  local calls = 0
  local t = setmetatable({[1] = 1, [3] = 3}, {__index = function(_, k)
    calls = calls + 1
    if k == 2 then return nil end
    return k
  end})
  H.eq("1=1", walk(t))
  H.eq(1, calls, "__index is asked once, for index 2")
end)

H.test("ipairs: a table without a metatable", function()
  -- Case 4 of DEBT-005.
  H.eq("1=10 2=20 3=30", walk({10, 20, 30}))
  H.eq("1=10", walk({10, nil, 30}))
  H.eq("", walk({nil, 20}))
end)

H.test("ipairs: raw values win over __index", function()
  local calls = 0
  local t = setmetatable({1, 2}, {__index = function(_, k)
    calls = calls + 1
    if k == 3 then return 3 end
  end})
  H.eq("1=1 2=2 3=3", walk(t))
  H.eq(2, calls, "__index is asked for 3 and for 4, never for the raw 1 and 2")
end)

H.test("ipairs: __index follows its own chain", function()
  -- The reference resolves __index through a metatable of the metatable.
  local inner = setmetatable({}, {__index = {[1] = "a", [2] = "b"}})
  local t = setmetatable({}, {__index = inner})
  H.eq("1=a 2=b", walk(t))
end)

H.test("ipairs: an error raised by __index propagates", function()
  local ok, err = pcall(function()
    for _ in ipairs(setmetatable({}, {__index = function() error("boom") end})) do end
  end)
  H.eq(false, ok)
  H.ok(tostring(err):find("boom", 1, true) ~= nil, "the original error arrives")
  -- And the iterator still works afterwards.
  H.eq("1=1", walk({1}))
end)

H.test("ipairs: a metatable installed after a hot loop is honoured", function()
  -- A recorded trace must not keep answering from the raw table once the
  -- metatable appears; both engines have to agree.
  local t = {1}
  local sum = 0
  for _ = 1, 300 do for _, v in ipairs(t) do sum = sum + v end end
  H.eq(300, sum)
  setmetatable(t, {__index = function(_, k) if k == 2 then return 2 end end})
  local sum2 = 0
  local n = 0
  for _ = 1, 300 do for _, v in ipairs(t) do sum2 = sum2 + v n = n + 1 end end
  H.eq(900, sum2, "1 + 2 per pass")
  H.eq(600, n)
end)

H.test("ipairs: the three results of the factory", function()
  local f, s, i = ipairs({})
  H.eq("function", type(f))
  H.eq(0, i)
  H.eq(3, select("#", ipairs({})))
  -- Without __ipairs the state is the table itself.
  local _, s2 = ipairs(setmetatable({}, {}))
  H.eq("table", type(s2))
end)

-- BEHAVIOUR-PIN(5.3): the iterator answers with no results at all when it
-- stops, where the reference returns one nil. The generic for treats both the
-- same, and the fork has always answered this way; the C body of the iterator
-- now does the same so that both paths agree.
H.test("ipairs: the iterator answers nothing when it stops (pinned)", function()
  local f, s, i = ipairs(setmetatable({1}, {__index = function() return nil end}))
  local n, v = f(s, 0)
  H.eq(1, n)
  H.eq(1, v)
  local name, value = f(s, 1)  -- past the raw value, __index says nil
  H.eq(nil, name)
  H.eq(nil, value)
  H.eq(0, select("#", f(s, 1)), "zero results, as before")
end)
