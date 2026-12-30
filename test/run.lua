-- Runner for the LuaJIT compatibility / regression suite.
--
-- Usage:
--   luajit test/run.lua                 run everything (JIT on, then JIT off)
--   luajit test/run.lua --no-jit        only run with the JIT engine disabled
--   luajit test/run.lua --jit-only      only run with the JIT engine enabled
--   luajit test/run.lua --filter=match  only run tests whose "file:name" matches
--   luajit test/run.lua --verbose       print every test, not just failures
--   luajit test/run.lua --list          list test ids and exit
--   luajit test/run.lua --timeout=SEC   per-file limit (default 60, 0 = none)
--   luajit test/run.lua cases/52_base.lua ...   run specific case files
--
-- Exit status: 0 if every test passed (skips are not failures), 1 otherwise.
--
-- The suite is intentionally framework-free: LuaJIT ships no tests, and an
-- external framework would add a dependency that users of this fork cannot be
-- expected to install. Output is TAP-like so it can be consumed by CI.
--
-- Every case file runs in *its own process* (DEBT-026). The parent starts
-- `luajit test/run.lua --child <file>` once per file, keeps the TAP that file
-- produced up to that point and, when the child dies or is cut by the timeout,
-- writes a failing test that names the file instead of losing the whole run.
-- A case that segfaults, calls os.exit() or loops forever therefore costs one
-- line of output, not the result of the other twenty-nine files. The price is
-- that a file which dies loses the [on]/[off] label of its last test: the
-- process is gone, so the runner cannot know which mode it was in.
--
-- `--child` is the internal half of that: it runs a single file in the modes
-- asked for and prints TAP numbered from 1. Nothing outside this file is
-- expected to pass it.

-- `--verbose` also marks the milestones before the first test (options,
-- harness, the compiler probe, case discovery, the feature probe). A build
-- where the runner dies before printing anything leaves an empty log, and the
-- milestone names the stage instead of the whole file: measured on loongarch64,
-- where the suite died with no line at all.
local VERBOSE = false
for _, a in ipairs(arg) do
  if a == "--verbose" or a == "-v" then VERBOSE = true end
end
local function mark(name)
  if VERBOSE then
    io.write("mark: ", name, "\n")
    io.stdout:flush()
  end
end
mark("start")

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
mark("harness loaded")

--------------------------------------------------------------------------
-- Options
--------------------------------------------------------------------------

local opts = { jit_modes = {}, dofiles = {}, timeout = 60 }
-- A while loop, not a for loop: under LUAJIT_ENABLE_LUA55COMPAT the control
-- variable of a for is read-only (ADR-029), and the `--child` option below
-- consumes the next argument.
local i = 1
while i <= #arg do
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
  elseif a:match("^%-%-timeout=") then
    local n = tonumber(a:match("^%-%-timeout=(.*)$"))
    if not n or n < 0 then
      io.stderr:write("bad --timeout: ", a, "\n")
      os.exit(2)
    end
    opts.timeout = n
  elseif a == "--child" then
    -- Internal: set by the parent below, never by a user.
    opts.child = arg[i+1]
    i = i + 1
  elseif a:match("^%-%-") then
    io.stderr:write("unknown option: ", a, "\n")
    os.exit(2)
  else
    opts.dofiles[#opts.dofiles+1] = a
  end
  i = i + 1
end
mark("options")
if #opts.jit_modes == 0 then opts.jit_modes = {"on", "off"} end

-- A build without a compiler backend (LJ_ARCH_NOJIT, e.g. s390x) refuses
-- jit.on() with "JIT compiler permanently disabled by build option". Running
-- the two modes there would produce zero tests and one abort per file, which
-- says nothing about the architecture; the interpreter is all there is, so one
-- mode is what gets measured -- and it is declared, not silently assumed.
mark("compiler probe")
local compiler_ok = pcall(jit and jit.on or function() error("no jit") end)
if jit then pcall(jit.off) end
if not compiler_ok then
  opts.jit_modes = {"off"}
  opts.no_compiler = true
end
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

mark("case discovery: " .. #files .. " files")

--------------------------------------------------------------------------
-- Binary feature probe: recorded once and exposed to the cases.
--------------------------------------------------------------------------

local function probe_features()
  local f = {}
  -- With --verbose every probe says its name *before* it runs, with the buffer
  -- flushed: a probe that takes the process down (a callback trampoline, a FFI
  -- cast, a coroutine) leaves the run with "the guest died" and no line at all,
  -- and the name of the probe is the only thing that separates a broken parser
  -- from a broken VM. Measured on loongarch64: the suite died before the first
  -- test and this line is what named `ffi.cast`.
  local function probe(name)
    if opts.verbose then
      io.write("probe: ", name, "\n")
      io.stdout:flush()
    end
  end
  local function try(code)
    probe(code)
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
  probe("meta52")
  f.meta52 = (function()
    local ok, len = pcall(function()
      return #setmetatable({}, {__len = function() return 7 end})
    end)
    return ok and len == 7
  end)()
  f.warn = try("type(warn)") == "function"
  f.coroutine_close = try("type(coroutine.close)") == "function"
  probe("cstacklimit")
  f.cstacklimit = try("type(debug.setcstacklimit)") == "function"
  probe("gc_modes")
  f.gc_modes = (function() return pcall(collectgarbage, "incremental") end)()
  probe("name_meta")
  f.name_meta = (function()
    return tostring(setmetatable({}, {__name = "flag_probe"})):
      find("flag_probe", 1, true) ~= nil
  end)()
  -- Language rule that a build can switch on: with LUAJIT_ENABLE_LUA55COMPAT
  -- the for-loop control variable is read-only (ADR-029), so this chunk does
  -- not compile. Probed by compiling, not by asking the build: the answer that
  -- matters is the one the parser gives.
  probe("for_readonly")
  f.for_readonly = (loadstring or load)("for i = 1, 2 do i = 1 end") == nil
  probe("lua52_env")
  f.lua52_env = (function()
    local loader = load or loadstring
    local chunk = loader and loader("return _ENV", "=env-probe", "tE")
    if not chunk then return false end
    local name = debug.getupvalue(chunk, 1)
    return name == "_ENV"
  end)()
  f.jit = jit and jit.version or "none"
  -- Whether the FFI can turn a Lua function into a C function pointer. The
  -- trampoline is machine code written per architecture (lj_ccallback.c), and
  -- the s390x port does not have one: the cast fails with a named error
  -- (DEBT-065), so the cases that call into Lua are reported as skipped
  -- instead of failing against a surface the architecture never had.
  probe("ffi_callbacks")
  f.ffi_callbacks = (function()
    local ok, ffi = pcall(require, "ffi")
    if not ok then return false end
    return (pcall(ffi.cast, "int (*)(int)", function(x) return x end))
  end)()
  -- Whether the running executable exports its own C symbols, i.e. whether
  -- ffi.C can reach luaL_newstate/lua_pcall of this very binary. A fully static
  -- build has no dynamic symbol table, so dlsym finds nothing and the cases that
  -- drive a second lua_State from C are reported as skipped with the reason
  -- instead of failing (the release builds of every target are shared).
  probe("exe_symbols")
  f.exe_symbols = (function()
    local ok, ffi = pcall(require, "ffi")
    if not ok then return false end
    -- A declaracao e a mesma que o caso faz: `ffi.C.nome` so resolve depois de
    -- um cdef, e redeclarar o mesmo tipo e aceito (o parser ignora o repetido).
    local okd = pcall(ffi.cdef, "typedef struct lua_State lua_State;\n"
      .. "lua_State *luaL_newstate(void);")
    if not okd then return false end
    local ok2, fn = pcall(function() return ffi.C.luaL_newstate end)
    return ok2 and fn ~= nil
  end)()
  -- Whether this build has a compiler at all: cases that assert something
  -- about compiled code have nothing to assert against when it does not.
  f.compiler = compiler_ok
  probe("tabgc")
  f.tabgc = (function()
    local hit = false
    do
      local t = setmetatable({}, {__gc = function() hit = true end})
    end
    collectgarbage() collectgarbage()
    return hit
  end)()
  f.not_tabgc = not f.tabgc
  return f
end
mark("feature probe")
H.features = probe_features()
mark("features measured")
if opts.no_compiler then
  io.write("note: this build has no compiler backend (LJ_ARCH_NOJIT); ",
           "the suite runs one mode, interpreter only\n")
end

--------------------------------------------------------------------------
-- Execution: one case file, one process (the --child half)
--------------------------------------------------------------------------

local total, passed, failed, skipped = 0, 0, 0, 0
local failures = {}

local function matches(id)
  return not opts.filter or id:find(opts.filter, 1, true) ~= nil
end

local function relative(file)
  return (file:gsub("^" .. testdir:gsub("%p", "%%%0") .. "/", ""))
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
    H.set_source(relative(file))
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

if opts.child then
  files = { opts.child }
  -- Unbuffered: a file that dies takes the libc buffer with it, and the whole
  -- point of running it in its own process is to keep what it managed to say.
  io.stdout:setvbuf("no")
  if opts.list then
    run_mode(opts.jit_modes[1])
    os.exit(0)
  end
  for _, mode in ipairs(opts.jit_modes) do
    run_mode(mode)
  end
  io.write(string.format(
    "\n%d tests, %d passed, %d failed, %d skipped (%s)\n",
    total, passed, failed, skipped, table.concat(opts.jit_modes, "+")))
  if failed > 0 then
    for _, f in ipairs(failures) do
      io.write(string.format("  # failed: [%s] %s: %s\n", f.mode, f.id, tostring(f.err)))
    end
    os.exit(1)
  end
  os.exit(0)
end

--------------------------------------------------------------------------
-- Execution: one process per file (the parent half)
--------------------------------------------------------------------------

local function shell_quote(s)
  return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

-- The interpreter that started this file, unless the caller says otherwise.
-- `arg[-1]` is the binary that run the script, and spawning it again is right on
-- the machine the suite was written for -- but not under an emulator: a run
-- started as `qemu-arm-static -L /usr/arm-linux-gnueabihf src/luajit
-- test/run.lua` has `arg[-1] == "src/luajit"`, an ARM binary the host cannot
-- execute, and every child would die with "Exec format error". A cross-arch run
-- therefore passes the whole invocation in LUAJIT_TEST_INTERPRETER (see the
-- multiarch workflow and test/README.md).
local interp = os.getenv("LUAJIT_TEST_INTERPRETER") or arg[-1] or "luajit"

-- `timeout(1)` is the only portable way to cut a child that is stuck in
-- compiled code: a count hook would do it from inside, but setting any hook
-- turns the JIT engine off, which is exactly what half of the suite measures.
-- So the limit is applied from outside and, on a system without the utility,
-- the run says so instead of pretending to have one.
local timeout_bin
local function find_timeout()
  if timeout_bin == nil then
    local r = os.execute("command -v timeout >/dev/null 2>&1")
    timeout_bin = (r == 0 or r == true)
  end
  return timeout_bin
end

-- os.execute returns the raw wait status in the 5.1 mode this fork keeps for
-- library code (exit status << 8, or the signal number when the child died),
-- and (ok, "exit"|"signal", code) under the 5.2 semantics. Both are decoded
-- here so the report can name the cause.
local function decode_status(...)
  local ok, how, code = ...
  if how ~= nil then
    if ok then return 0, nil, 0 end
    return nil, how == "signal" and "signal" or "exit", code
  end
  local status = ok
  if type(status) ~= "number" then return nil, "exit", 0 end
  if status == 0 then return 0, nil, 0 end
  if status <= 255 then return nil, "signal", status end
  return nil, "exit", math.floor(status / 256)
end

local function read_all(path)
  local f = io.open(path, "r")
  if not f then return "" end
  local s = f:read("*a") or ""
  f:close()
  return s
end

local function run_child(file)
  local out = os.tmpname()
  -- interp is verbatim: it may be `qemu-arm-static -L <sysroot> src/luajit`.
  local parts = { interp, shell_quote(script), "--child", shell_quote(file) }
  if opts.filter then parts[#parts+1] = "--filter=" .. shell_quote(opts.filter) end
  if opts.list then parts[#parts+1] = "--list" end
  -- The child always speaks: the parent counts what it cannot see.
  if not opts.list then parts[#parts+1] = "--verbose" end
  if #opts.jit_modes == 1 then
    parts[#parts+1] = opts.jit_modes[1] == "on" and "--jit-only" or "--no-jit"
  end
  local cmd = table.concat(parts, " ")
  if opts.timeout > 0 and find_timeout() then
    cmd = string.format("timeout -k 5 %d %s", opts.timeout, cmd)
  end
  local r1, r2, r3 = os.execute(cmd .. " >" .. shell_quote(out) .. " 2>&1")
  local text = read_all(out)
  os.remove(out)
  return text, decode_status(r1, r2, r3)
end

-- One line of TAP per test that the child managed to report, renumbered so the
-- stream the caller reads has a single counter across files; the child's own
-- summary is dropped, the parent writes the only one.
local function merge(text)
  local tail, failed_here = {}, 0
  for line in text:gmatch("[^\r\n]+") do
    local verdict = line:match("^(not ok) ") or line:match("^(ok) ")
    if verdict then
      total = total + 1
      local skip = line:find(" # SKIP ", 1, true) ~= nil
      -- Same shape as a single-process run: a passing test is only printed
      -- under --verbose, a skip and a failure always.
      local show = opts.verbose or skip or verdict == "not ok"
      if verdict == "not ok" then
        failed = failed + 1
        failed_here = failed_here + 1
      elseif skip then
        skipped = skipped + 1
      else
        passed = passed + 1
      end
      if show then
        local rest = line:match("^not ok%s+%d+ %- (.*)$") or
          line:match("^ok%s+%d+ %- (.*)$") or line
        io.write(string.format("%s %d - %s\n", verdict, total, rest))
      end
    elseif line:match("^%s+# ") and not line:match("^%s+# failed: ") then
      -- Diagnostics of a failing test (and the file:line of the case).
      io.write(line, "\n")
    elseif line:match("^Bail out!") then
      tail.bail = line:match("^Bail out!%s*(.*)$")
    elseif line ~= "" and not line:match("^%d+ tests, ") then
      tail.sanitizer = tail.sanitizer or
        line:match("SUMMARY: (%a+Sanitizer: %a+)")
      tail[#tail+1] = line
    end
  end
  return tail, failed_here
end

-- A child that did not finish is a failing test of its own: the run keeps
-- going, and the line names the file that has to be looked at.
local function report_abort(rel, tail, failed_here, exit, kind, code)
  local reason
  if tail.bail then
    reason = "the file refused to run: " .. tail.bail
  elseif code == 124 or code == 137 then
    reason = string.format("the file did not finish within %d s", opts.timeout)
  elseif kind == "signal" or (code and code > 128) then
    -- The shell turns the signal into 128 + n; both spellings are the same
    -- accident and the report names the signal either way.
    local sig = kind == "signal" and code or code - 128
    reason = string.format("the process died on signal %d", sig)
  elseif tail.sanitizer then
    -- An instrumented build turns the crash into exit 1 with a report; saying
    -- "exited with status 1" there would hide the only useful word in it.
    reason = "the process died in " .. tail.sanitizer
  elseif exit ~= 0 and failed_here == 0 then
    reason = string.format("the process exited with status %d without " ..
      "reporting a failing test", code)
    if code == 126 or code == 127 then
      reason = string.format("cannot run the case file: '%s' did not start " ..
        "(status %d); set LUAJIT_TEST_INTERPRETER to the interpreter that " ..
        "started this run", interp, code)
    end
  else
    return false
  end
  total = total + 1
  failed = failed + 1
  io.write(string.format("not ok %d - %s: the case file did not finish\n", total, rel))
  io.write(string.format("  # %s\n", reason))
  for i = #tail, math.max(1, #tail - 5), -1 do
    io.write(string.format("  # | %s\n", tail[i]))
  end
  return true
end

if opts.list then
  -- The list is the ids, one per test; it comes from the children, unchanged.
  for _, file in ipairs(files) do
    local text = run_child(file)
    for line in text:gmatch("[^\r\n]+") do
      if line:match("^ok%s") and not line:find(" # SKIP ", 1, true) then
        io.write(line, "\n")
      end
    end
  end
  os.exit(0)
end

if opts.timeout > 0 and not find_timeout() then
  io.write("# timeout(1) not found: --timeout=", opts.timeout,
    " cannot be enforced, a hung case file will hang this run\n")
end

for _, file in ipairs(files) do
  local rel = relative(file)
  local text, exit, kind, code = run_child(file)
  local tail, failed_here = merge(text)
  report_abort(rel, tail, failed_here, exit, kind, code)
end

--------------------------------------------------------------------------
-- Report
--------------------------------------------------------------------------

io.write(string.format(
  "\n%d tests, %d passed, %d failed, %d skipped (%s)\n",
  total, passed, failed, skipped, table.concat(opts.jit_modes, "+")))

if failed > 0 then
  io.write("\nLook at the file named above first:\n")
  io.write("  luajit test/run.lua --filter=<case> --verbose\n")
  os.exit(1)
end

os.exit(0)
