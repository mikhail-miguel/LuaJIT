-- Keep the numbers in README.md reconciled with the generated matrix.
--
-- WHY THIS EXISTS
--   The front page of the project states a compatibility degree and a set of
--   counts. Both are *outputs*: the counts come from `make inventory`
--   (test/tools/inventory.lua, which runs the probes against the built binary)
--   and the degree comes from the title of the most recent release notes. A
--   hand-written number in a README is a number nobody recomputes, and it goes
--   stale the first time a stage adds a check — the same argument as DEBT-044
--   for the matrix itself, applied one file further out.
--
-- HOW IT WORKS
--   It parses docs/compat/matrix.md three ways and refuses to agree with
--   itself unless all three match:
--
--     1. the per-version section headers  ("## Lua 5.2 -- 30/45 conformant (2 partial)")
--     2. the status column of every row   ("| OK | `LUA52-GOTO` | ...")
--     3. the totals line                  ("Totals: **54 OK**, **8 partial**, ...")
--
--   then renders the two blocks that README.md carries between markers and
--   compares them with what is written there.
--
-- USAGE
--   tools/docs/readme.lua            -- check; exit 1 when README.md is stale
--   tools/docs/readme.lua --write    -- rewrite the two blocks in README.md
--   tools/docs/readme.lua --print    -- print the blocks, touch nothing
--
--   `make docscheck` runs the check; `make compat` runs it after the inventory,
--   so a stage that changes the matrix and forgets the README fails the gate.

local root = (arg and arg[0] and arg[0]:match("^(.*)/tools/docs/readme%.lua$")) or ""
if root == "" then root = "." end
local matrix_path = root .. "/docs/compat/matrix.md"
local readme_path = root .. "/README.md"
local releases_dir = root .. "/docs/releases"

local write, print_only = false, false
for _, a in ipairs(arg) do
  if a == "--write" then write = true
  elseif a == "--print" then print_only = true
  elseif a == "--check" then -- default, accepted for symmetry
  else
    io.stderr:write(string.format("readme: unknown argument %q\n", a))
    os.exit(2)
  end
end

local function slurp(path)
  local f = assert(io.open(path, "r"), "cannot open " .. path)
  local text = f:read("*a")
  f:close()
  return text
end

------------------------------------------------------------------------------
-- 1. Parse the matrix, three ways.
------------------------------------------------------------------------------

local matrix = slurp(matrix_path)

local version_order, per_version = {}, {}
local counted = { OK = 0, PARTIAL = 0, ABSENT = 0, total = 0 }

for line in matrix:gmatch("[^\n]+") do
  -- "## Lua 5.2 -- 30/45 conformant (2 partial)"
  local ver, ok, total, partial = line:match(
    "^## Lua (%d+%.%d+) %-%- ?(%d+)/(%d+) conformant %((%d+) partial%)")
  if ver then
    if not per_version[ver] then
      per_version[ver] = { header = { ok = 0, total = 0, partial = 0 }, rows = { OK = 0, PARTIAL = 0, ABSENT = 0 } }
      version_order[#version_order + 1] = ver
    end
    local h = per_version[ver].header
    h.ok, h.total, h.partial = tonumber(ok), tonumber(total), tonumber(partial)
  else
    -- "| ABSENT | `LUA52-ENV` | lang | high | _ENV variable ... |"
    -- (Lua patterns have no alternation: read the status, then check it.)
    local status = line:match("^| (%u+) | `")
    if status and (status == "OK" or status == "PARTIAL" or status == "ABSENT") then
      local current = version_order[#version_order]
      if not current then
        io.stderr:write("readme: matrix row before the first section header\n")
        os.exit(1)
      end
      per_version[current].rows[status] = per_version[current].rows[status] + 1
      counted[status] = counted[status] + 1
      counted.total = counted.total + 1
    end
  end
end

-- The totals line is the third independent statement of the same numbers.
local t_ok, t_partial, t_absent, t_checks =
  matrix:match("Totals: %*%*(%d+) OK%*%*, %*%*(%d+) partial%*%*, %*%*(%d+) absent%*%*,? ?%((%d+) checks%)")
if not t_ok then
  -- The generated header spells it without the trailing comma variant.
  t_ok, t_partial, t_absent, t_checks =
    matrix:match("Totals: %*%*(%d+) OK%*%*, %*%*(%d+) partial%*%*, %*%*(%d+) absent%*%* %((%d+) checks%)")
end
if not t_ok then
  io.stderr:write("readme: cannot find the totals line in docs/compat/matrix.md\n")
  os.exit(1)
end
t_ok, t_partial, t_absent, t_checks = tonumber(t_ok), tonumber(t_partial), tonumber(t_absent), tonumber(t_checks)

local problems = {}
local function expect(cond, message)
  if not cond then problems[#problems + 1] = message end
end

expect(#version_order > 0, "no per-version sections found in the matrix")
for _, ver in ipairs(version_order) do
  local v = per_version[ver]
  local h, r = v.header, v.rows
  expect(h.total > 0, string.format("Lua %s has no header numbers", ver))
  expect(h.ok == r.OK,
    string.format("Lua %s: header says %d OK, rows say %d", ver, h.ok, r.OK))
  expect(h.partial == r.PARTIAL,
    string.format("Lua %s: header says %d partial, rows say %d", ver, h.partial, r.PARTIAL))
  expect(h.total == r.OK + r.PARTIAL + r.ABSENT,
    string.format("Lua %s: header says %d checks, rows say %d", ver, h.total,
      r.OK + r.PARTIAL + r.ABSENT))
  v.absent = r.ABSENT
end
expect(counted.OK == t_ok,
  string.format("totals say %d OK, rows count %d", t_ok, counted.OK))
expect(counted.PARTIAL == t_partial,
  string.format("totals say %d partial, rows count %d", t_partial, counted.PARTIAL))
expect(counted.ABSENT == t_absent,
  string.format("totals say %d absent, rows count %d", t_absent, counted.ABSENT))
expect(counted.total == t_checks,
  string.format("totals say %d checks, rows count %d", t_checks, counted.total))

if #problems > 0 then
  io.stderr:write("readme: docs/compat/matrix.md does not agree with itself:\n")
  for _, p in ipairs(problems) do io.stderr:write("  - " .. p .. "\n") end
  io.stderr:write("readme: run `make inventory` and commit the result\n")
  os.exit(1)
end

------------------------------------------------------------------------------
-- 2. The declared degree comes from the most recent release notes.
------------------------------------------------------------------------------

local function version_key(v)
  local a, b, c = v:match("^(%d+)%.(%d+)%.(%d+)$")
  if not a then return nil end
  return tonumber(a) * 1000000 + tonumber(b) * 1000 + tonumber(c)
end

local newest_version, newest_key
local pipe = io.popen("ls -1 " .. releases_dir .. " 2>/dev/null")
if pipe then
  for name in pipe:lines() do
    local v = name:match("^compat55%-(%d+%.%d+%.%d+)%.md$")
    local key = v and version_key(v)
    if key and (not newest_key or key > newest_key) then
      newest_version, newest_key = v, key
    end
  end
  pipe:close()
end
if not newest_version then
  io.stderr:write("readme: no docs/releases/compat55-X.Y.Z.md found\n")
  os.exit(1)
end

local notes_path = string.format("%s/compat55-%s.md", releases_dir, newest_version)
local title = slurp(notes_path):match("^# ([^\n]+)")
if not title then
  io.stderr:write("readme: " .. notes_path .. " has no title line\n")
  os.exit(1)
end
local tag, degree = title:match("^(LuaJIT 2%.1 compat55%-%d+%.%d+%.%d+): (.+)$")
if not tag then
  io.stderr:write("readme: release title is not in the three-block form: " .. title .. "\n")
  os.exit(1)
end

------------------------------------------------------------------------------
-- 3. Render the two blocks.
------------------------------------------------------------------------------

local out = {}
local function emit(s) out[#out + 1] = s end

emit("| versão-alvo | OK | partial | absent | verificações |")
emit("|-------------|----|---------|--------|--------------|")
for _, ver in ipairs(version_order) do
  local v = per_version[ver]
  emit(string.format("| Lua %s | %d | %d | %d | %d |", ver, v.header.ok, v.header.partial, v.absent, v.header.total))
end
emit(string.format("| **total** | **%d** | **%d** | **%d** | **%d** |", t_ok, t_partial, t_absent, t_checks))
local stats = table.concat(out, "\n")

local degree_block = string.format(
  "Última release: **[`v2.1-compat55-%s`](https://github.com/mikhail-miguel/LuaJIT/releases/tag/v2.1-compat55-%s)** — " ..
  "título publicado: “%s”.\nGrau declarado ali: **%s**.",
  newest_version, newest_version, title, degree)

if print_only then
  print(stats)
  print("")
  print(degree_block)
  os.exit(0)
end

------------------------------------------------------------------------------
-- 4. Compare with (or rewrite) README.md.
------------------------------------------------------------------------------

local START_STATS, END_STATS = "<!-- matriz:start -->", "<!-- matriz:end -->"
local START_DEGREE, END_DEGREE = "<!-- grau:start -->", "<!-- grau:end -->"

local function replace_block(text, start_marker, end_marker, body)
  local s, e = text:find(start_marker, 1, true)
  if not s then return nil, "missing " .. start_marker end
  local _, ee = text:find(end_marker, s, true)
  if not ee then return nil, "missing " .. end_marker end
  -- `ee` is the index of the last character of the end marker: the tail starts
  -- one past it, and the marker itself has to be put back.
  local before = text:sub(1, s + #start_marker - 1)
  local after = text:sub(ee + 1)
  return before .. "\n" .. body .. "\n" .. end_marker .. after
end

local readme = slurp(readme_path)
local new_readme, err = replace_block(readme, START_STATS, END_STATS, stats)
if not new_readme then
  io.stderr:write("readme: README.md: " .. err .. "\n")
  os.exit(1)
end
new_readme, err = replace_block(new_readme, START_DEGREE, END_DEGREE, degree_block)
if not new_readme then
  io.stderr:write("readme: README.md: " .. err .. "\n")
  os.exit(1)
end

if write then
  if new_readme == readme then
    print("readme: README.md already up to date")
  else
    local f = assert(io.open(readme_path, "w"))
    f:write(new_readme)
    f:close()
    print("readme: rewrote the generated blocks in README.md")
  end
  os.exit(0)
end

if new_readme ~= readme then
  io.stderr:write("readme: README.md does not match docs/compat/matrix.md and the release notes\n")
  local a, b = readme:gsub("\r", ""), new_readme:gsub("\r", "")
  local al, bl = {}, {}
  for line in a:gmatch("[^\n]*") do al[#al + 1] = line end
  for line in b:gmatch("[^\n]*") do bl[#bl + 1] = line end
  for i = 1, math.max(#al, #bl) do
    if al[i] ~= bl[i] then
      io.stderr:write(string.format("  line %d\n    committed: %s\n    generated: %s\n",
        i, al[i] or "", bl[i] or ""))
      break
    end
  end
  io.stderr:write("readme: run `tools/docs/readme.lua --write` and commit the result\n")
  os.exit(1)
end

print(string.format("readme: README.md matches the matrix (%d checks: %d OK, %d partial, %d absent) and the %s title",
  t_checks, t_ok, t_partial, t_absent, tag))
