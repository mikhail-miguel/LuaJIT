-- lua_resetthread() (Lua 5.4 C API): the contract, checked through the C API
-- of the running binary.
--
-- `lua_resetthread(L)` is the reference's `lua_closethread(L, NULL)`: close the
-- pending to-be-closed variables of a thread, put it back in the state a fresh
-- thread has, and report the outcome as a status code. The object that survives
-- is the one a `__close` raised, else the error the thread died with; it is
-- left on top of the stack of the reset thread.
--
-- Two deliberate differences from the reference, both documented in the entry
-- of the matrix (LUA54API-RESETTHREAD) and in docs/compat/03-state.md:
--   * the `__close` metamethods run on the thread that calls, like
--     coroutine.close() (DEBT-007), instead of on the thread being reset;
--   * resetting the thread that is calling is refused with LUA_ERRRUN and
--     "cannot reset a running thread", where the reference unwinds the frames
--     of its own caller. That case is covered by the C probe
--     test/tools/refprobe/resetthread.c, not here: this file cannot name its
--     own lua_State.
--
-- The expected statuses and stack shapes come from the reference run recorded
-- in that probe (Lua 5.4.9; the five cases agree, and the sixth is the
-- divergence). The suite runs the file on every architecture of the multiarch
-- workflow.
--
-- Not here: resuming a thread after the reset. The reference returns LUA_ERRRUN;
-- this fork's `lua_resume()` is the 5.1 one, which requires a function on the
-- stack of the thread it resumes, and after a reset there is none -- on x86-64
-- that comes back as an error status, on arm it aborts the process with
-- "unprotected error in call to Lua API (attempt to call a thread value)". That
-- is a caller error under the 5.1 contract and it predates this function, so it
-- stays out of the suite, is measured by the C probe (case 5) and is declared in
-- ADR-045.

local H = require "harness"

local LUA_OK, LUA_YIELD, LUA_ERRRUN = 0, 1, 2

local ok, ffi = pcall(require, "ffi")
local have = false
if ok then
  ok = pcall(ffi.cdef, [[
    typedef struct lua_State lua_State;
    lua_State *luaL_newstate(void);
    void luaL_openlibs(lua_State *L);
    void lua_close(lua_State *L);
    int luaL_loadstring(lua_State *L, const char *s);
    int lua_pcall(lua_State *L, int nargs, int nresults, int errfunc);
    lua_State *lua_newthread(lua_State *L);
    int lua_resume(lua_State *L, int nargs);
    int lua_resetthread(lua_State *L);
    int lua_status(lua_State *L);
    int lua_gettop(lua_State *L);
    const char *lua_tolstring(lua_State *L, int idx, unsigned long *len);
    void lua_settop(lua_State *L, int idx);
    void lua_pushlstring(lua_State *L, const char *s, unsigned long len);
  ]])
  -- A symbol of the API that is not there makes the whole file meaningless;
  -- the probe answers "no" instead of failing on every architecture whose
  -- linker did not export the Lua symbols.
  have = ok and pcall(function() return ffi.C.lua_resetthread end)
end

-- Runs `src` on the main state and returns its single result as a string.
local function run(L, src)
  assert(ffi.C.luaL_loadstring(L, src) == LUA_OK, "load: " .. src)
  assert(ffi.C.lua_pcall(L, 0, 1, 0) == LUA_OK, "call: " .. src)
  local s = ffi.C.lua_tolstring(L, -1, nil)
  local res = s ~= nil and ffi.string(s) or nil
  ffi.C.lua_settop(L, -2)
  return res
end

-- Compiles `src` onto the stack of `co` and resumes it once.
local function start(co, src)
  assert(ffi.C.luaL_loadstring(co, src) == LUA_OK, "load: " .. src)
  return ffi.C.lua_resume(co, 0)
end

local function top_string(L)
  local s = ffi.C.lua_tolstring(L, -1, nil)
  return s ~= nil and ffi.string(s) or nil
end

H.test_if(have, "a fresh thread resets with LUA_OK and keeps an empty stack",
          function()
  local L = ffi.C.luaL_newstate()
  ffi.C.luaL_openlibs(L)
  local co = ffi.C.lua_newthread(L)
  H.eq(LUA_OK, ffi.C.lua_status(co))
  H.eq(LUA_OK, ffi.C.lua_resetthread(co))
  H.eq(0, ffi.C.lua_gettop(co))
  ffi.C.lua_settop(L, -2)
  ffi.C.lua_close(L)
end)

H.test_if(have, "a suspended thread closes its pending variables with nil error",
          function()
  local L = ffi.C.luaL_newstate()
  ffi.C.luaL_openlibs(L)
  local co = ffi.C.lua_newthread(L)
  H.eq(LUA_YIELD, start(co,
    "closed = 0\n" ..
    "local x <close> = setmetatable({}, {__close = function(o, err)\n" ..
    "  closed = closed + 1; close_err = err end})\n" ..
    "coroutine.yield()\n"))
  H.eq("0", run(L, "return tostring(closed)"))
  H.eq(LUA_OK, ffi.C.lua_resetthread(co))
  H.eq(LUA_OK, ffi.C.lua_status(co))
  H.eq(0, ffi.C.lua_gettop(co))
  H.eq("1", run(L, "return tostring(closed)"))
  H.eq("nil", run(L, "return tostring(close_err)"))
  ffi.C.lua_settop(L, -2)
  ffi.C.lua_close(L)
end)

H.test_if(have, "a thread that died with an error reports it and keeps it",
          function()
  local L = ffi.C.luaL_newstate()
  ffi.C.luaL_openlibs(L)
  local co = ffi.C.lua_newthread(L)
  H.eq(LUA_ERRRUN, start(co,
    "closed = 0\n" ..
    "local x <close> = setmetatable({}, {__close = function()\n" ..
    "  closed = closed + 1 end})\n" ..
    "error('boom')\n"))
  H.eq(LUA_ERRRUN, ffi.C.lua_resetthread(co))
  H.eq(LUA_OK, ffi.C.lua_status(co))
  H.eq(1, ffi.C.lua_gettop(co))
  local msg = top_string(co) or ""
  H.ok(msg:find("boom", 1, true) ~= nil, "error object: " .. msg)
  H.eq("1", run(L, "return tostring(closed)"))
  ffi.C.lua_settop(L, -2)
  ffi.C.lua_close(L)
end)

H.test_if(have, "an error raised by __close wins over the thread's own error",
          function()
  local L = ffi.C.luaL_newstate()
  ffi.C.luaL_openlibs(L)
  local co = ffi.C.lua_newthread(L)
  H.eq(LUA_YIELD, start(co,
    "closed = 0\n" ..
    "local x <close> = setmetatable({}, {__close = function()\n" ..
    "  closed = closed + 1; error('close-failed') end})\n" ..
    "coroutine.yield()\n"))
  H.eq(LUA_ERRRUN, ffi.C.lua_resetthread(co))
  H.eq(1, ffi.C.lua_gettop(co))
  local msg = top_string(co) or ""
  H.ok(msg:find("close-failed", 1, true) ~= nil, "error object: " .. msg)
  H.eq("1", run(L, "return tostring(closed)"))
  ffi.C.lua_settop(L, -2)
  ffi.C.lua_close(L)
end)

