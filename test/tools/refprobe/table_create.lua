-- Probe: contract of table.create in Lua 5.5.
-- Covers arity, preallocation semantics (nothing is filled), numeric-string
-- coercion, "number has no integer representation" and "out of range" on both
-- arguments, and the INT_MAX ceiling of the reference.
-- The callee name in the message is normalised: LuaJIT cannot resolve the name
-- of a fast function called from a Lua frame through pcall (pre-existing, it
-- affects every builtin; the direct-call name is compared separately in the
-- evidence document).
local cases = {
  {"create(3)",        function() return #table.create(3) end},
  {"create(3,2)",      function() return #table.create(3, 2) end},
  {"create(0)",        function() return #table.create(0) end},
  {"create()",         function() return table.create() end},
  {"create(nil)",      function() return table.create(nil) end},
  {"create(true)",     function() return table.create(true) end},
  {"create('x')",      function() return table.create("x") end},
  {"create(2.5)",      function() return table.create(2.5) end},
  {"create(-1)",       function() return table.create(-1) end},
  {"create(-1.0)",     function() return table.create(-1.0) end},
  {"create('3')",      function() return #table.create("3") end},
  {"create('2.5')",    function() return table.create("2.5") end},
  {"create('x', 1)",   function() return table.create("x", 1) end},
  {"create(2^31)",     function() return table.create(2^31) end},
  {"create(2^32-1)",   function() return table.create(2^32-1) end},
  {"create(1e10)",     function() return table.create(1e10) end},
  {"create(-1e40)",    function() return table.create(-1e40) end},
  {"create(0/0)",      function() return table.create(0/0) end},
  {"create(math.huge)",function() return table.create(math.huge) end},
  {"create(1,-1)",     function() return table.create(1, -1) end},
  {"create(1,2.5)",    function() return table.create(1, 2.5) end},
  {"create(1,2^31)",   function() return table.create(1, 2^31) end},
  {"create(1,nil)",    function() return #table.create(1, nil) end},
  {"create(1,2,3)",    function() return type(table.create(1, 2, 3)) end},
  {"arity",            function() return select("#", table.create(1)) end},
  {"type",             function() return type(table.create(1)) end},
  {"first key",        function()
                         local t = table.create(4)
                         return t[1] == nil and next(t) == nil
                       end},
  {"fill after create",function()
                         local t = table.create(2)
                         t[1], t[2] = "a", "b"
                         return #t .. t[1] .. t[2]
                       end},
}
for _, c in ipairs(cases) do
  local ok, res = pcall(c[2])
  if ok then
    io.write(string.format("%-18s ok    %s\n", c[1], tostring(res)))
  else
    local msg = tostring(res):gsub("^.-:%d+: ", ""):gsub("to '[^']*'", "to <fn>")
    io.write(string.format("%-18s error %s\n", c[1], msg))
  end
end
