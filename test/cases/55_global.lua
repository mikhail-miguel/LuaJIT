-- Lua 5.5 `global` declarations (ADR-027).
--
-- Every measurement here was compared against the Lua 5.5.1 reference built
-- from the v5.5.1 tag of the github.com/lua/lua mirror; the probe scripts live
-- in test/tools/refprobe/ and the divergences we accept are listed in
-- docs/audit/7-evidence.md.
--
-- Contract of this file:
--   * `global` is a *contextual* keyword: it only starts a declaration when the
--     next token is a Name or `*`, so every use of `global` as an ordinary
--     identifier keeps working (see regression/09_ident_global.lua).
--   * a chunk with at least one declaration is in strict-globals mode from the
--     declaration onward; a chunk without one is exactly as permissive as 5.1.
--   * the mode is per chunk: it never outlives the chunk and never reaches a
--     chunk loaded later.

local H = require "harness"

local load_s = loadstring or load

-- Compile `src` and return the function, or nil plus the message.
local function compile(src)
  return load(src, "=chunk", "t", setmetatable({}, {__index = _G}))
end

H.test("global declares globals and initialises them", function()
  H.eq(1, assert(compile("global x = 1; return x"))())
  H.eq(3, assert(compile("global a, b = 1, 2; return a + b"))())
  -- Without an initialiser the name is declared; the global keeps its value.
  H.eq(nil, assert(compile("global z; return z"))())
  -- Multiple assignment semantics are the ones of plain assignment.
  H.eq("2,1", assert(compile("global a, b = 1, 2; b, a = a, b; return a..','..b"))())
  -- The initialiser runs before the names are declared (5.5: b is nil).
  H.eq(nil, assert(compile("global a, b = 1, a; return b"))())
end)

H.test("strict mode: undeclared globals are a compile error", function()
  local cases = {
    "global a = 1; return undeclared_read",
    "global a = 1; undeclared_call()",
    "global a = 1; undeclared_write = 2",
    "global a = 1; return tostring(a)",     -- stdlib names are globals too
    "global a = 1; return _G.a",            -- and so is _G
    "global t; t:method()",                 -- declared: no compile error (runtime instead)
  }
  for _, src in ipairs(cases) do
    local f, err = compile(src)
    if src:find("t:method") then
      H.ok(f, "a declared global must compile")
    else
      H.ok(not f, "expected a compile error for: " .. src)
      H.ok(err:find("variable '.*' not declared") ~= nil, err)
    end
  end
  -- The exact text the reference produces.
  local _, err = compile("global a = 1; return nope")
  H.ok(err:find("variable 'nope' not declared", 1, true) ~= nil, err)
end)

H.test("strict mode carries declarations across blocks and functions", function()
  -- A declaration inside a block is visible after the block (scope = function).
  H.eq(1, assert(compile("do global y = 1 end; return y"))())
  H.eq(1, assert(compile("if true then global z = 1 end; return z"))())
  -- ... and inside functions defined after it.
  H.eq(2, assert(compile("global w = 1; local f = function() w = 2 end; f(); return w"))())
  local f = compile("global w = 1; local g = function() zz = 2 end; return g")
  H.ok(not f, "a nested function inherits strict mode")
end)

H.test("strict mode starts at the declaration and stays in its chunk", function()
  -- Code before the declaration is compiled while the chunk is still permissive.
  H.eq(nil, assert(compile("local r = undeclared; global x = 1; return r"))())
  H.eq(1, assert(compile("local f = function() return undeclared end; global x = 1; return 1"))())
  -- A declaration inside a nested function does not make the outer one strict.
  H.eq(1, assert(compile("local f = function() global g = 1 end; f(); return 1"))())
  -- A chunk loaded later starts from scratch.
  local env = setmetatable({}, {__index = _G})
  assert(load("global leaked = 1; return leaked", "=a", "t", env))()
  H.eq(7, assert(load("return 7", "=b", "t", env))())
  H.eq(nil, assert(load("return not_declared_here", "=c", "t", env))())
end)

H.test("global * turns strict mode off", function()
  H.eq(nil, assert(compile("global *; return nope"))())
  H.eq(1, assert(compile("global *; nope = 1; return nope"))())
end)

H.test("global <const>", function()
  H.eq(2, assert(compile("global a <const> = 1; return a + 1"))())
  local _, err = compile("global a <const> = 1; a = 2")
  H.ok(err and err:find("attempt to assign to const variable 'a'", 1, true) ~= nil, tostring(err))
  _, err = compile("global a <const> = 1; local f = function() a = 2 end")
  H.ok(err and err:find("attempt to assign to const variable 'a'", 1, true) ~= nil, tostring(err))
  _, err = compile("global a <const> = 1; function a() end")
  H.ok(err and err:find("attempt to assign to const variable 'a'", 1, true) ~= nil, tostring(err))
  -- Only the annotated name is const.
  H.eq(2, assert(compile("global a <const>, b = 1; b = 2; return b"))())
end)

H.test("global <close>, unknown attributes and duplicate declarations", function()
  local _, err = compile("global a <close> = 1")
  H.ok(err and err:find("global variables cannot be to-be-closed", 1, true) ~= nil, tostring(err))
  _, err = compile("global a <wat> = 1")
  H.ok(err and err:find("unknown attribute 'wat'", 1, true) ~= nil, tostring(err))
  -- 5.5 reports this at run time; this fork rejects it while compiling, with
  -- the same message (declared deviation, docs/audit/7-evidence.md).
  _, err = compile("global a = 1; global a = 2")
  H.ok(err and err:find("global 'a' already defined", 1, true) ~= nil, tostring(err))
end)

H.test("declarations leave nothing in the bytecode", function()
  local f = assert(compile("global d = 10; return d + 1"))
  H.eq(11, f())
  local dumped = string.dump(f)
  -- The declaration is a compile-time construct: the dump is a plain
  -- assignment to a global, so it carries no syntax for a later loader.
  H.ok(dumped:find("global", 1, true) == nil, "dump must not carry the keyword")
  local reloaded = assert(load_s(dumped))
  H.eq(11, reloaded())
  -- Loading the dump later does not put the loading chunk in strict mode.
  H.eq(nil, assert(load_s(string.dump(assert(compile("return undef_in_dump")))))())
end)

H.test("a declaring chunk honours setfenv", function()
  local f = assert(load("global g = 1; g = g + 41; return g"))
  local env = {}
  setfenv(f, env)
  H.eq(42, f())
  H.eq(42, env.g)
  local r = assert(load("global g = 1; return g"))
  setfenv(r, {})
  H.eq(1, r())
end)

local jit_util
if jit then
  local ok, mod = pcall(require, "jit.util")
  if ok then jit_util = mod end
end

H.needs("compiler")  -- the trace only exists where there is a compiler
H.test_if(jit_util ~= nil, "a declared global is traced like any other", function()
  local make = assert(compile([[
    global n = 0
    return function(k)
      for i = 1, k do n = n + 1 end
      return n
    end
  ]]))
  local bump = make()
  local jiton = jit.status()
  jit.opt.start("hotloop=1")
  H.eq(100, bump(100))
  local ntraces = 0
  for i = 1, 64 do
    if jit_util.traceinfo(i) then ntraces = ntraces + 1 end
  end
  if jiton then  -- with the JIT disabled by the runner there is nothing to trace
    H.ok(ntraces > 0, "expected at least one trace for the loop over a declared global")
  end
  H.eq(110, bump(10))
  jit.off()
  H.eq(120, bump(10))
  jit.on()
end)
H.needs()  -- the rest of the file does not need a compiler
