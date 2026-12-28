-- Runner for the LuaJIT compatibility / regression suite.
--
-- Usage:
--   luajit test/run.lua                 run everything (JIT on, then JIT off)
--   luajit test/run.lua --no-jit        only run with the JIT engine disabled
--   luajit test/run.lua --jit-only      only run with the JIT engine enabled
--   luajit test/run.lua --filter=match  only run tests whose "file:name" matches
--   luajit test/run.lua --verbose       print every test, not just failures
--   luajit test/run.lua --list          list test ids and exit
--   luajit test/run.lua cases/52_base.lua ...   run specific case files
--
-- Exit status: 0 if every test passed (skips are not failures), 1 otherwise.
--
-- The suite is intentionally framework-free: LuaJIT ships no tests, and an
-- external framework would add a dependency that users of this fork cannot be
-- expected to install. Output is TAP-like so it can be consumed by CI.

local script = arg[0]:gsub("\\", "/")
local testdir = script:match("^(.*)/[^/]*$") or "."
local rootdir = testdir:gsub("/test$", "")
if rootdir == testdir then rootdir = "." end

package.path = table.concat({
  testdir .. "/?.lua",
  rootdir .. "/src/?.lua",
  rootdir .. "/src/?/init.lua",
  package.path,
}, ";")

local H = require "harness"

--------------------------------------------------------------------------
-- Options
--------------------------------------------------------------------------

local opts = { jit_modes = {}, dofiles = {} }
for i = 1, #arg do
  local a = arg[i]
  if a == "--no-jit" then
    opts.jit_modes = {"off"}
  elseif a == "--jit-only" then
    opts.jit_modes = {"on"}
  elseif a == "--verbose" or a == "-v" then
    opts.verbose = true
  elseif a == "--list" then
    opts.list = true
  elseif a:match("^%-%-filter=") then
    opts.filter = a:match("^%-%-filter=(.*)$")
  elseif a:match("^%-%-") then
    io.stderr:write("unknown option: ", a, "\n")
    os.exit(2)
  else
    opts.dofiles[#opts.dofiles+1] = a
  end
end
if #opts.jit_modes == 0 then opts.jit_modes = {"on", "off"} end
if #opts.dofiles == 0 then opts.dofiles = {"cases"} end

--------------------------------------------------------------------------
-- Case discovery
--------------------------------------------------------------------------

local function is_dir(path)
  local f = io.open(path .. "/.", "r")
  if f then f:close() return true end
  -- Portable enough: try to open a directory as a file. On Linux this
  -- succeeds and reads fail, so fall back to shell-free probing.
  local p = io.popen and io.popen('test -d "' .. path .. '" && echo yes')
  if p then local r = p:read("*l") p:close() return r == "yes" end
  return false
end

local function list_lua_files(dir, out)
  out = out or {}
  local p = io.popen and io.popen('ls -1 "' .. dir .. '" 2>/dev/null')
  if not p then return out end
  local names = {}
  for line in p:lines() do names[#names+1] = line end
  p:close()
  table.sort(names)
  for _, name in ipairs(names) do
    local path = dir .. "/" .. name
    if name:match("%.lua$") then
      out[#out+1] = path
    elseif is_dir(path) then
      list_lua_files(path, out)
    end
  end
  return out
end

local function file_exists(path)
  local f = io.open(path, "r")
  if f then f:close() return true end
  return false
end

local files = {}
for _, spec in ipairs(opts.dofiles) do
  -- Accept paths relative to the working directory as well as to test/.
  local full = spec
  if not (is_dir(full) or file_exists(full)) then
    full = testdir .. "/" .. spec
  end
  if is_dir(full) then
    list_lua_files(full, files)
  else
    files[#files+1] = full
  end
end

--------------------------------------------------------------------------
-- Binary feature probe: recorded once and exposed to the cases.
--------------------------------------------------------------------------

local function probe_features()
  local f = {}
  local function try(code)
    local fn = (loadstring or load)("return " .. code)
    if not fn then return nil end
    local ok, v = pcall(fn)
    if not ok then return nil end
    return v
  end
  f.has = try("type(rawlen)")
  f.load_string = try("type(load)")
  f.bitops = try("7 & 3") == 3
  f.idiv = try("7 // 2") == 3
  f.utf8 = try("type(utf8)")
  f.pack = try("type(string.pack)")
  f.table_pack = try("type(table.pack)")
  f.warn = try("type(warn)")
  f.close = try("type(coroutine.close)")
  f.maxinteger = try("math.maxinteger")
  -- Surfaces that a build can switch off with LUAJIT_DISABLE_* (DEBT-024).
  f.rawlen = try("type(rawlen)") == "function"
  f.table_pack = try("type(table.pack)") == "function"
  f.table_unpack = try("type(table.unpack)") == "function"
  f.searchers = try("type(package)") == "table" and
    type(package.searchers) == "table"
  f.debug_uservalue = try("type(debug.getuservalue)") == "function"
  f.running_extra = try("select('#', coroutine.running())") == 2
  f.meta52 = (function()
    local ok, len = pcall(function()
      return #setmetatable({}, {__len = function() return 7 end})
    end)
    return ok and len == 7
  end)()
  f.warn = try("type(warn)") == "function"
  f.coroutine_close = try("type(coroutine.close)") == "function"
  f.cstacklimit = try("type(debug.setcstacklimit)") == "function"
  f.gc_modes = (function() return pcall(collectgarbage, "incremental") end)()
  f.name_meta = (function()
    return tostring(setmetatable({}, {__name = "flag_probe"})):
      find("flag_probe", 1, true) ~= nil
  end)()
  -- Language rule that a build can switch on: with LUAJIT_ENABLE_LUA55COMPAT
  -- the for-loop control variable is read-only (ADR-029), so this chunk does
  -- not compile. Probed by compiling, not by asking the build: the answer that
  -- matters is the one the parser gives.
  f.for_readonly = (loadstring or load)("for i = 1, 2 do i = 1 end") == nil
  f.jit = jit and jit.version or "none"
  return f
end
H.features = probe_features()

--------------------------------------------------------------------------
-- Execution
--------------------------------------------------------------------------

local total, passed, failed, skipped = 0, 0, 0, 0
local failures = {}

local function matches(id)
  return not opts.filter or id:find(opts.filter, 1, true) ~= nil
end

local function run_mode(mode)
  if mode == "on" then
    if jit then jit.on() end
  else
    if jit then jit.off() end
  end
  if jit then jit.flush() end

  -- Reload the case files so that each mode gets fresh closures.
  H.tests = {}
  for _, file in ipairs(files) do
    local rel = file:gsub("^" .. testdir:gsub("%p", "%%%0") .. "/", "")
    H.set_source(rel)
    local chunk, err = (loadfile or loadstring)(file)
    if not chunk then
      io.write(string.format("Bail out! cannot load %s: %s\n", file, tostring(err)))
      os.exit(1)
    end
    local ok, loaderr = pcall(chunk)
    if not ok then
      io.write(string.format("Bail out! error loading %s: %s\n", file, tostring(loaderr)))
      os.exit(1)
    end
  end

  -- A feature name that H.needs() asked for but the probe does not know would
  -- skip its tests silently, so it is a hard error instead.
  local unknown = {}
  for feature in pairs(H.requested_features) do
    if H.features[feature] == nil then unknown[#unknown+1] = feature end
  end
  if #unknown > 0 then
    table.sort(unknown)
    io.write("Bail out! unknown build feature(s) requested by a case: ",
      table.concat(unknown, ", "), "\n")
    os.exit(1)
  end

  for _, t in ipairs(H.tests) do
    local id = t.source .. ":" .. t.name
    if matches(id) then
      total = total + 1
      local skip = t.opts.skip
      if skip then
        skipped = skipped + 1
        -- Skips are printed with their reason, not only counted: a build with
        -- LUAJIT_DISABLE_* has to say which tests it did not run and why
        -- (DEBT-024), or a green run hides a surface that was never tested.
        io.write(string.format("ok %d - [%s] %s # SKIP %s\n",
          total, mode, id, tostring(t.opts.reason)))
      else
        local ok, err = pcall(t.fn)
        if ok then
          passed = passed + 1
          if opts.list then io.write("ok   ", id, "\n") end
          if opts.verbose then io.write(string.format("ok %d - [%s] %s\n", total, mode, id)) end
        else
          failed = failed + 1
          failures[#failures+1] = { id = id, mode = mode, line = t.line, err = err }
          io.write(string.format("not ok %d - [%s] %s\n", total, mode, id))
          io.write(string.format("  # %s:%d: %s\n", t.source, t.line, tostring(err)))
        end
      end
    end
  end
end

if opts.list then
  run_mode(opts.jit_modes[1])
  os.exit(0)
end

for _, mode in ipairs(opts.jit_modes) do
  run_mode(mode)
end

--------------------------------------------------------------------------
-- Report
--------------------------------------------------------------------------

io.write(string.format(
  "\n%d tests, %d passed, %d failed, %d skipped (%s)\n",
  total, passed, failed, skipped, table.concat(opts.jit_modes, "+")))

if failed > 0 then
  io.write("\nFailures:\n")
  for _, f in ipairs(failures) do
    io.write(string.format("  - [%s] %s\n      %s\n", f.mode, f.id, tostring(f.err)))
  end
  os.exit(1)
end

os.exit(0)
