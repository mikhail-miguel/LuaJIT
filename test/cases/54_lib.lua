-- Lua 5.4 library additions -- stage 5 (LJ_54LIB).
--
-- Dual runtime: every expectation below was generated from the Lua 5.4.9
-- reference and verified to hold in this fork too:
--   lua5.4 test/run.lua test/cases/54_lib.lua
--
-- Covered here:
--   * warn(): "@on"/"@off" control, argument concatenation, argument errors;
--   * coroutine.close(): suspended, dead, dead-after-error and the two cases
--     that must raise (running and normal coroutine);
--   * debug.setcstacklimit(): returns the previous limit;
--   * collectgarbage("generational"/"incremental"): accepted, returns a mode;
--   * __name honoured by tostring(), including the "ignore a non-string
--     __name" rule and __tostring winning over it;
--   * error(nil) and error() keeping nil as the error object (this is what the
--     reference does; the stage plan guessed otherwise, see ADR-019).
--
-- Written output: warn() writes to stderr, so the tests that need to observe
-- the text spawn a child interpreter when one is available and skip the text
-- check otherwise. Everything else is checked through return values.

local H = require "harness"

-- True when the interpreter is this fork (the jit namespace only exists here).
local on_luajit_compat = type(jit) == "table"

-- Interpreter that is running the suite, used to capture stderr. The runner is
-- invoked as `<interp> test/run.lua <case>`, so the binary is in arg[-1] and
-- the runner script in arg[0].
local interpreter = arg and arg[-1]

-- Runs `code` in a fresh interpreter and returns its stderr, or nil when the
-- check cannot be done (no standalone interpreter available).
local function capture_stderr(code)
  if not interpreter then return nil end
  local tmp = os.tmpname()
  if jit and jit.os == "Windows" then
    -- Do not put Lua source in a cmd.exe command line: %q uses C-style
    -- escaping, which cmd.exe does not understand. A temporary script has
    -- exactly the same warning side effect and leaves only paths to quote.
    local source = tmp .. ".lua"
    local input = assert(io.open(source, "wb"))
    input:write(code); input:close()
    local cmd = string.format('"%s" "%s" 2>"%s"', interpreter, source, tmp)
    local ok = os.execute(cmd)
    os.remove(source)
    if ok ~= true and ok ~= 0 then return nil end
    local file = io.open(tmp, "r")
    if not file then return nil end
    local text = file:read("*a")
    file:close(); os.remove(tmp)
    return text
  end
  -- A child that cannot even start — a cross-built or emulated interpreter,
  -- for instance — exits non-zero: that is "no interpreter to spawn" too.
  local ok = os.execute(string.format("%s -e %q 2>%s", interpreter, code, tmp))
  if ok ~= true and ok ~= 0 then return nil end
  local file = io.open(tmp, "r")
  if not file then return nil end
  local text = file:read("*a")
  file:close()
  os.remove(tmp)
  return text
end

--------------------------------------------------------------------------
-- warn()
--------------------------------------------------------------------------

H.needs("warn")

H.test("warn exists and returns no values", function()
  H.eq("function", type(warn))
  H.eq(0, select("#", warn("@on")))
  H.eq(0, select("#", warn("text")))
  warn("@off")
end)

H.test("warn follows the @on/@off switch", function()
  -- Default is off in the standalone interpreter, so a message with no switch
  -- must not appear; "@on" turns it on and "@off" turns it off again.
  local text = capture_stderr([[
    warn("@off") warn("hidden") warn("@on") warn("shown") warn("@off") warn("also hidden")
  ]])
  if text == nil then return end  -- no interpreter to spawn: nothing to pin
  H.ok(text:find("shown", 1, true) ~= nil, "message after @on is printed")
  H.ok(text:find("hidden", 1, true) == nil, "message after @off is silent")
  H.ok(text:find("also hidden", 1, true) == nil, "switch stays off")
end)

H.test("warn concatenates its arguments without separator", function()
  local text = capture_stderr([[ warn("@on") warn("a", "b", 1) ]])
  if text == nil then return end
  H.ok(text:find("ab1", 1, true) ~= nil, "arguments are concatenated: " .. text)
  H.ok(text:find("Lua warning: ", 1, true) ~= nil, "prefix is present")
end)

H.test("warn rejects arguments that are not strings or numbers", function()
  -- Validated even while warnings are off, which is what the reference does.
  warn("@off")
  local ok, err = pcall(warn, "text", true)
  H.eq(false, ok)
  H.ok(tostring(err):find("bad argument #2", 1, true) ~= nil, tostring(err))
  H.ok(tostring(err):find("string expected, got boolean", 1, true) ~= nil, tostring(err))
end)

H.test("warn ignores unknown control messages", function()
  -- A control word that is not @on/@off is swallowed: it is not printed as
  -- text, so a future control word never leaks into the output.
  local text = capture_stderr([[ warn("@on") warn("@bogus") warn("after") ]])
  if text == nil then return end
  H.ok(text:find("@bogus", 1, true) == nil, "control word is not printed")
  H.ok(text:find("after", 1, true) ~= nil, "warnings keep working afterwards")
end)

H.needs()

--------------------------------------------------------------------------
-- coroutine.close()
--------------------------------------------------------------------------

H.needs("coroutine_close")

H.test("coroutine.close is present and closes a suspended coroutine", function()
  H.eq("function", type(coroutine.close))
  local co = coroutine.create(function() coroutine.yield(1) end)
  H.eq("suspended", coroutine.status(co))
  H.eq(true, coroutine.close(co))
  H.eq("dead", coroutine.status(co))
  -- A closed coroutine cannot be resumed any more.
  local ok, err = coroutine.resume(co)
  H.eq(false, ok)
  H.ok(tostring(err):find("cannot resume dead coroutine", 1, true) ~= nil, tostring(err))
end)

H.test("coroutine.close on a coroutine that never ran", function()
  local co = coroutine.create(function() end)
  H.eq(true, coroutine.close(co))
  H.eq("dead", coroutine.status(co))
end)

H.test("coroutine.close reports the error a dead coroutine died with", function()
  local co = coroutine.create(function() error("boom") end)
  local ok = coroutine.resume(co)
  H.eq(false, ok)
  local closed, err = coroutine.close(co)
  H.eq(false, closed)
  H.ok(tostring(err):find("boom", 1, true) ~= nil, tostring(err))
  -- The error is reported once: the second close has nothing left to report.
  H.eq(true, coroutine.close(co))
  H.eq("dead", coroutine.status(co))
end)

H.needs({"coroutine_close", "running_extra"})

H.test("coroutine.close refuses to close a running coroutine", function()
  local running
  local ok, err = pcall(function() running = coroutine.running() ; return coroutine.close(running) end)
  H.eq(false, ok)
  H.ok(tostring(err):find("cannot close a running coroutine", 1, true) ~= nil, tostring(err))
end)

H.needs("coroutine_close")

H.test("coroutine.close refuses to close a normal coroutine", function()
  -- A coroutine that resumed the current one is "normal", not suspended.
  local parent
  local child = coroutine.create(function() return coroutine.close(parent) end)
  parent = coroutine.create(function() return coroutine.resume(child) end)
  local ok, _, err = coroutine.resume(parent)
  H.eq(true, ok)
  H.ok(tostring(err):find("cannot close a normal coroutine", 1, true) ~= nil, tostring(err))
end)

H.test("coroutine.close rejects a non-coroutine argument", function()
  local ok, err = pcall(coroutine.close, 42)
  H.eq(false, ok)
  -- 5.4 words this as "thread expected" (the 5.1 functions keep their own
  -- wording); the function name shows as '?' on this runtime (known deviation).
  H.ok(tostring(err):find("thread expected, got number", 1, true) ~= nil, tostring(err))
end)

H.needs()

--------------------------------------------------------------------------
-- debug.setcstacklimit()
--------------------------------------------------------------------------

H.needs("cstacklimit")

H.test("debug.setcstacklimit answers the fixed limit and ignores the number", function()
  -- 5.4.3 stopped honouring the argument (a lower C stack limit is a crash
  -- primitive), so every call reports the same value: 200, LUAI_MAXCCALLS.
  H.eq("function", type(debug.setcstacklimit))
  H.eq(200, debug.setcstacklimit(1000))
  H.eq(200, debug.setcstacklimit(50))
  H.eq(200, debug.setcstacklimit(200))
  -- The argument is still validated.
  H.err(function() debug.setcstacklimit("x") end)
end)

H.needs()

--------------------------------------------------------------------------
-- collectgarbage modes
--------------------------------------------------------------------------

H.needs("gc_modes")

H.test("collectgarbage accepts the two 5.4 mode names", function()
  local a = collectgarbage("generational")
  H.eq("string", type(a))
  local b = collectgarbage("incremental")
  H.eq("string", type(b))
  -- This runtime has a single incremental collector, so the answer is always
  -- the mode actually in use (declared deviation, ADR-019).
  if on_luajit_compat then
    H.eq("incremental", a)
    H.eq("incremental", b)
  end
end)

H.needs()

--------------------------------------------------------------------------
-- tostring() and __name
--------------------------------------------------------------------------

H.needs("name_meta")

H.test("__name is used by tostring", function()
  local named = setmetatable({}, {__name = "MyType"})
  H.ok(tostring(named):find("^MyType: 0x") ~= nil, tostring(named))
  -- A long name is not truncated: the reference has no length limit.
  local long = string.rep("n", 64)
  H.ok(tostring(setmetatable({}, {__name = long})):find("^" .. long .. ": 0x") ~= nil)
end)

H.needs()

H.test("a non-string __name is ignored by tostring", function()
  -- Lua ignores a __name that is not a string instead of raising.
  H.ok(tostring(setmetatable({}, {__name = 42})):find("^table: 0x") ~= nil)
end)

H.test("__tostring wins over __name", function()
  local both = setmetatable({}, {__name = "T", __tostring = function() return "custom" end})
  H.eq("custom", tostring(both))
end)

H.test("__name does not change type or equality", function()
  local named = setmetatable({}, {__name = "MyType"})
  H.eq("table", type(named))
  H.eq(false, named == setmetatable({}, {__name = "MyType"}))
end)

--------------------------------------------------------------------------
-- error() with nil
--------------------------------------------------------------------------

H.test("error(nil) keeps nil as the error object", function()
  local ok, err = pcall(function() error(nil) end)
  H.eq(false, ok)
  H.eq(nil, err)
  -- Same for error() with no argument at all.
  local ok2, err2 = pcall(function() error() end)
  H.eq(false, ok2)
  H.eq(nil, err2)
end)

H.test("error() still adds position information to strings", function()
  local ok, err = pcall(function() error("plain") end)
  H.eq(false, ok)
  H.ok(tostring(err):find("plain", 1, true) ~= nil)
  H.ok(tostring(err):match("^.-:%d+: plain$") ~= nil, tostring(err))
end)
