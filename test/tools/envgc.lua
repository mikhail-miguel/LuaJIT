-- Same input for pre-E and E builds. Record whether E actually took effect.
local mode = assert(arg[1])
local f = assert(load("return x", "=envgc", mode, {x = 42}))
assert(f() == 42)
local name = debug.getupvalue(f, 1)
io.stderr:write(mode, " uv1=", name or "-", "\n")
collectgarbage("collect")
assert(f() == 42)
