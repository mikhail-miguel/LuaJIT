local H = require "harness"
local probes = require "tools.audit.contracts"

local function check(id, expected)
  H.test(id, function() H.eq(expected, probes[id]()) end)
end

check("LUA52-SEARCHPATH", "true,true,true,false")
check("LUA52-UPVALUEID", "true,4,false,false")
check("LUA52-IO-LINES-FMT", "12,true,34,true,true,false")
check("LUA53-IDIV-CDATA", "-4,-4,3,false")
check("LUA53-BITOPS", "false,true,3,5,5,-1,0,0,1,1")
check("LUA53-ESC-U", "00,7f,c280,dfbf,e0a080,efbfbf,f0908080,f48fbfbf,err,err,err")
check("LUA53-TABLE-MOVE", "nil,nil,false")
check("LUA53-MATH-FLOOR-INT", "integer,integer,integer,float,float,false,true,true")
check("LUA53-REMOVED-ALIASES", "true,true,42,4,false,false,false,nil")
check("LUA54-FOR-READONLY", H.features.for_readonly and "false,false,true,true" or "true,true,true,true")
check("LUA54-RANDOM-INT", "-3,false,false,true,integer,true")
