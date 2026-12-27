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

local current_source = H.source

function H.set_source(name)
  current_source = name
  H.source = name
end

--------------------------------------------------------------------------
-- Registration
--------------------------------------------------------------------------

-- Register a test.
--   name   human readable test name
--   fn     function to run; may return a value (ignored)
--   opts   optional table: { skip = true, [[why]], jit = false }
function H.test(name, fn, opts)
  H.tests[#H.tests+1] = {
    name = name,
    fn = fn,
    opts = opts or {},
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
      fmt(expect), type(expect), fmt(actual), type(actual),
      msg and (" -- " .. msg) or ""), 2)
  end
  return actual
end

function H.neq(expect, actual, msg)
  if expect == actual and type(expect) == type(actual) then
    H.fail(string.format("expected a value different from %s%s",
      fmt(expect), msg and (" -- " .. msg) or ""), 2)
  end
  return actual
end

function H.near(expect, actual, eps, msg)
  eps = eps or 1e-12
  if type(actual) ~= "number" or math.abs(expect - actual) > eps then
    H.fail(string.format("expected ~%s, got %s%s", fmt(expect), fmt(actual),
      msg and (" -- " .. msg) or ""), 2)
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
      fmt(pattern), msg and (" -- " .. msg) or ""), 2)
  end
  if pattern then
    local s = tostring(err)
    if not s:find(pattern) then
      H.fail(string.format("error %s does not match %s%s", fmt(s), fmt(pattern),
        msg and (" -- " .. msg) or ""), 2)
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
      msg and (" -- " .. msg) or ""), 2)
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
