-- Probe: contract of table.create in Lua 5.5 (argument checks, arity).
local cases = {
  {"create(3)",        function() return #table.create(3) end},
  {"create(3,2)",      function() return #table.create(3, 2) end},
  {"create(0)",        function() return #table.create(0) end},
  {"create()",         function() return table.create() end},
  {"create(2.5)",      function() return table.create(2.5) end},
  {"create(-1)",       function() return table.create(-1) end},
  {"create('3')",      function() return #table.create("3") end},
  {"create('x')",      function() return table.create("x") end},
  {"create(nil)",      function() return table.create(nil) end},
  {"create(true)",     function() return table.create(true) end},
  {"create(1,2,3)",    function() return table.create(1, 2, 3) end},
  {"arity",            function() return select("#", table.create(1)) end},
  {"type",             function() return type(table.create(1)) end},
}
for _, c in ipairs(cases) do
  local ok, res = pcall(c[2])
  io.write(string.format("%-20s %s\n", c[1],
    ok and ("ok    " .. tostring(res)) or ("error " .. tostring(res):gsub("^.-:%d+: ", ""))))
end
