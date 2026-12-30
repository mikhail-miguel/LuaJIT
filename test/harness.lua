-- Test harness for the LuaJIT compatibility suite.
--
-- Case files live in test/cases/**.lua and register tests with H.test().
-- The runner (test/run.lua) executes every registered test twice: once with
-- the JIT engine enabled and once with it disabled, so that interpreter and
-- compiled paths are both covered by the same assertions.
--
-- Design goals:
--   * zero dependencies, runs on a bare LuaJIT 2.1 build;
--   * deterministic and fast (no I/O in tests unless a case needs it);
--   * useful failure messages (expected vs. actual, as source values).

local H = {}

-- Work with both the 5.1 and the 5.2+ name for the table unpacking helper.
local unpack = table.unpack or unpack

-- Registry of tests, in declaration order.
H.tests = {}
-- Name of the file that is currently being loaded.
H.source = "?"
-- Set of features that the running binary advertises (filled by run.lua).
H.features = {}
-- Feature requested by H.needs() in the file being loaded, if any.
H.requested_features = {}

local current_source = H.source
-- Active build-time requirement, see H.needs() below.
local needed_features

function H.set_source(name)
  current_source = name
  H.source = name
  needed_features = nil
end

--------------------------------------------------------------------------
-- Build-time feature gate
--------------------------------------------------------------------------

-- Which build switch removes which feature, and what the feature is called in
-- the output. The list is closed on purpose: a feature name that is not here is
-- an error (checked by the runner), not a silent skip.
local FEATURE_FLAG = {
  rawlen = {"LUAJIT_DISABLE_LUA52LIB", "rawlen"},
  table_pack = {"LUAJIT_DISABLE_LUA52LIB", "table.pack"},
  table_unpack = {"LUAJIT_DISABLE_LUA52LIB", "table.unpack"},
  searchers = {"LUAJIT_DISABLE_LUA52LIB", "package.searchers"},
  debug_uservalue = {"LUAJIT_DISABLE_LUA52LIB",
    "debug.getuservalue/setuservalue"},
  running_extra = {"LUAJIT_DISABLE_LUA52LIB",
    "the second result of coroutine.running"},
  meta52 = {"LUAJIT_DISABLE_LUA52META", "__len/__pairs/__ipairs for tables"},
  warn = {"LUAJIT_DISABLE_LUA54LIB", "warn"},
  coroutine_close = {"LUAJIT_DISABLE_LUA54LIB", "coroutine.close"},
  cstacklimit = {"LUAJIT_DISABLE_LUA54LIB", "debug.setcstacklimit"},
  gc_modes = {"LUAJIT_DISABLE_LUA54LIB", "the 5.4 names of collectgarbage"},
  name_meta = {"LUAJIT_DISABLE_LUA54LIB", "__name honoured by tostring"},
  lua52_env = {why = "this build does not expose a Lua-level loader for per-chunk lexical _ENV"},
  -- Not a LUAJIT_DISABLE_* flag: an architecture without a compiler backend
  -- (LJ_ARCH_NOJIT, e.g. s390x) has the whole JIT switched off in lj_arch.h, and
  -- a test that compares the compiler against the interpreter has nothing to
  -- compare.
  compiler = {"LJ_ARCH_NOJIT", "the compiler backend"},
  -- Also not a LUAJIT_DISABLE_* flag: the callback trampoline is machine code
  -- written per architecture, and one architecture (s390x) has none, so the
  -- cast that would create it fails with a named error (DEBT-065). The entry
  -- carries the reason verbatim, because no flag name explains it.
  ffi_callbacks = {why = "this architecture has no FFI callback trampoline"},
  -- __gc on tables is enabled by default (DEBT-033/DEBT-078); a build with
  -- LUAJIT_DISABLE_TABGC restores the 5.1-compatible behaviour, so the 5.1 pin
  -- is skipped there and the tabgc probe is skipped here.
  not_tabgc = {why = "__gc on tables is enabled by default"},
  tabgc = {why = "__gc on tables is disabled in this build"},

  -- Also not a flag: a fully static binary is not linked against libdl and its
  -- own symbols never reach .dynsym, so ffi.C cannot resolve luaL_newstate of
  -- the running executable. The test that needs a second lua_State driven from
  -- C says so instead of failing against a table that is not there.
  exe_symbols = {why = "this build does not export its own C symbols " ..
    "(a fully static binary has no dynamic symbol table)"},
}

H.FEATURE_FLAG = FEATURE_FLAG

-- Declare that the tests registered from here on depend on build-time features
-- (DEBT-024). A build with LUAJIT_DISABLE_* switches a whole surface off; the
-- tests of that surface are then reported as skipped, naming the flag that
-- removed it, instead of failing against a surface the build never had.
-- H.needs() with no argument clears the requirement.
--
--   H.needs("rawlen")                    -- one feature
--   H.needs({"coroutine_close", "running_extra"})   -- all of them
--   ... tests ...
--   H.needs()
function H.needs(features)
  if features == nil then
    needed_features = nil
    return
  end
  if type(features) == "string" then features = {features} end
  needed_features = features
  for _, feature in ipairs(features) do
    H.requested_features[feature] = true
  end
end

-- Why the active requirement is unmet, or nil when it is met.
local function unmet_reason()
  if not needed_features then return nil end
  for _, feature in ipairs(needed_features) do
    if not H.features[feature] then
      local spec = FEATURE_FLAG[feature]
      if spec then
        if spec.why then return spec.why end
        -- The flag is the usual cause, not the only one: an architecture whose
        -- VM never implemented the surface reports the same absence (s390x did
        -- for __len before item 12b). The reason says both, because a skip that
        -- names the wrong cause is worse than no reason at all.
        return spec[1] .. " removes " .. spec[2] ..
          " (or this build does not implement it)"
      end
      return "missing feature " .. feature
    end
  end
  return nil
end

--------------------------------------------------------------------------
-- Registration
--------------------------------------------------------------------------

-- Register a test.
--   name   human readable test name
--   fn     function to run; may return a value (ignored)
--   opts   optional table: { skip = true, [[why]], jit = false }
function H.test(name, fn, opts)
  opts = opts or {}
  local reason = unmet_reason()
  if reason then opts = { skip = true, reason = reason } end
  H.tests[#H.tests+1] = {
    name = name,
    fn = fn,
    opts = opts,
    source = current_source,
    line = debug.getinfo(2, "l").currentline,
  }
end

-- Register a test only when a predicate holds. Used for tests that can only
-- pass once a compatibility stage lands; the runner reports them as skipped.
function H.test_if(cond, name, fn, opts)
  opts = opts or {}
  if not cond then opts = { skip = true, reason = opts.reason or "precondition" } end
  H.test(name, fn, opts)
end

--------------------------------------------------------------------------
-- Assertions
--------------------------------------------------------------------------

local function msgof(msg)
  if msg == nil then return "" end
  return " -- " .. tostring(msg)
end

local function fmt(v)
  local t = type(v)
  if t == "string" then
    return string.format("%q", v)
  elseif t == "table" then
    -- Stable-ish rendering, good enough for diagnostics.
    local parts = {}
    for i = 1, math.min(#v, 8) do parts[#parts+1] = fmt(v[i]) end
    return "{" .. table.concat(parts, ", ") .. (#v > 8 and ", ..." or "") .. "}"
  end
  return tostring(v)
end
H.fmt = fmt

function H.fail(msg, level)
  error(msg, (level or 1) + 1)
end

function H.ok(cond, msg)
  if not cond then
    H.fail(msg and ("assertion failed: " .. msg) or "assertion failed", 2)
  end
  return cond
end

-- Compare two values: same type and same value (no coercion).
function H.eq(expect, actual, msg)
  if expect ~= actual or type(expect) ~= type(actual) then
    H.fail(string.format("expected %s (%s), got %s (%s)%s",
      fmt(expect), type(expect), fmt(actual), type(actual), msgof(msg)), 2)
  end
  return actual
end

function H.neq(expect, actual, msg)
  if expect == actual and type(expect) == type(actual) then
    H.fail(string.format("expected a value different from %s%s",
      fmt(expect), msgof(msg)), 2)
  end
  return actual
end

function H.near(expect, actual, eps, msg)
  eps = eps or 1e-12
  if type(actual) ~= "number" or math.abs(expect - actual) > eps then
    H.fail(string.format("expected ~%s, got %s%s", fmt(expect), fmt(actual),
      msgof(msg)), 2)
  end
  return actual
end

-- Expect fn(...) to raise an error whose message matches `pattern`
-- (Lua pattern syntax, matched against tostring of the error value).
function H.err(fn, pattern, msg, ...)
  local args = {n = select("#", ...), ...}
  local ok, err = pcall(fn, unpack(args, 1, args.n))
  if ok then
    H.fail(string.format("expected an error matching %s, but call succeeded%s",
      fmt(pattern), msgof(msg)), 2)
  end
  if pattern then
    local s = tostring(err)
    if not s:find(pattern) then
      H.fail(string.format("error %s does not match %s%s", fmt(s), fmt(pattern),
        msgof(msg)), 2)
    end
  end
  return err
end

-- Expect fn(...) to complete without raising.
function H.noerr(fn, msg, ...)
  local n = select("#", ...)
  local args = {n = n, ...}
  local ok, err = pcall(function()
    return fn(unpack(args, 1, n))
  end)
  if not ok then
    H.fail(string.format("unexpected error: %s%s", tostring(err),
      msgof(msg)), 2)
  end
end

--------------------------------------------------------------------------
-- Helpers used by several cases
--------------------------------------------------------------------------

-- Returns true if the global library `name` exists.
function H.has_lib(name)
  return type(rawget(_G, name)) == "table"
end

-- Returns true if field `k` of table `t` is a function.
function H.has_fn(t, k)
  return type(t) == "table" and type(rawget(t, k)) == "function"
end

-- Format a number the way Lua 5.3+ would print it in error messages.
function H.typefull(v)
  return type(v)
end

return H
