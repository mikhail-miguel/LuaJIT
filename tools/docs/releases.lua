-- Keep the release index (docs/releases/README.md) shaped like a table and its
-- tags anchored to their notes.
--
-- WHY THIS EXISTS
--   The publication table in docs/releases/README.md is the audit trail of what
--   was actually published: one row per release, three columns (release, the
--   attachments with their sizes, and how the run verified them). On
--   2026-12-29 the table was reconstructed for 0.0.14..0.0.25 from `ls-remote`,
--   the releases API, the `release.yml` runs and the versioned notes -- and the
--   reconstruction found that the 0.0.12 row had been pasted **twice into
--   itself** (1650 bytes where 825 belonged), with a `||` join where the two
--   copies met. Nothing failed: markdown renders the extra cells as extra
--   columns and a reader sees a row that silently says the same thing twice.
--   A hand-checked table is a table nobody re-checks, exactly the argument that
--   created tools/docs/readme.lua one file further out.
--
-- HOW IT WORKS
--   1. every row of the "## Estado da publicação" table must have exactly three
--      columns (four `|`), so a duplicated or merged row is a failure, not a
--      cosmetic surprise;
--   2. every `v2.1-compat55-0.0.N` release named in that table must have its
--      notes file (`compat55-0.0.N.md`), and the H1 of those notes must name the
--      same tag as the file name -- the title on GitHub is derived from the tag,
--      so a mismatch means the notes and the release disagree about what was
--      published. The seven pre-`v2.1-compat55` releases are out of this check
--      on purpose: their release names (`compat55-0.0.1`...) and their notes
--      files (`compat-3b.md`...) use two different naming schemes, and inventing
--      a mapping here would be guessing, not checking.
--
-- USAGE
--   tools/docs/releases.lua          -- check; exit 1 when the index is wrong
--
--   The tag -> commit half of the audit is *not* here on purpose: it needs the
--   network (`git ls-remote`) and this check runs in the clean-clone job, which
--   is offline by design. What is checkable offline is the shape and the
--   anchors; the commit of each tag is recorded in the table and is re-checked
--   when a release closes.

local root = "docs/releases"
local index = root .. "/README.md"
local failures = 0

local function fail(fmt, ...)
  io.stderr:write(("releases: " .. fmt .. "\n"):format(...))
  failures = failures + 1
end

local function readlines(path)
  local lines, n = {}, 0
  for line in io.lines(path) do
    n = n + 1
    lines[n] = line
  end
  return lines
end

local function count(s, pat)
  local n = 0
  for _ in s:gmatch(pat) do n = n + 1 end
  return n
end

-- 1. shape of the publication table -------------------------------------------
local lines = readlines(index)
local in_table, rows = false, 0
for i = 1, #lines do
  local line = lines[i]
  if line == "## Estado da publicação" then
    in_table = true
  elseif in_table and line:sub(1, 3) == "## " then
    in_table = false
  elseif in_table and line:sub(1, 2) == "| " and not line:match("^| release")
      and not line:match("^|%-") then
    rows = rows + 1
    local pipes = count(line, "|")
    if pipes ~= 4 then
      fail("line %d: the publication row has %d columns, not 3 (the row was " ..
           "duplicated or merged): %.60s...", i, pipes - 1, line)
    end
    if line:find("||", 1, true) then
      fail("line %d: the publication row contains '||' (two rows glued " ..
           "together): %.60s...", i, line)
    end
  end
end
if rows == 0 then
  fail("%s: the publication table has no rows", index)
end

-- 2. every modern release in the table has notes, and the notes name it ------
local order, seen = {}, {}
for i = 1, #lines do
  local name = lines[i]:match("^| `v2%.1%-compat55%-(0%.0%.%d+)` %|")
  if name and not seen[name] then
    seen[name] = true
    order[#order + 1] = name
  end
end

for _, name in ipairs(order) do
  local path = root .. "/compat55-" .. name .. ".md"
  local f = io.open(path, "r")
  if not f then
    fail("%s: listed in the table, but the notes file is missing", path)
  else
    local h1 = f:read("*l") or ""
    f:close()
    -- "# LuaJIT 2.1 compat55-0.0.14: ..." -> "compat55-0.0.14"
    local tag = h1:match("^# LuaJIT 2%.1 (compat55%S-):")
    if tag ~= "compat55-" .. name then
      fail("%s: the H1 names '%s', the file is 'compat55-%s'", path,
           tag or h1:sub(1, 60), name)
    end
  end
end

if failures > 0 then
  os.exit(1)
end
print(("releases: the publication table holds %d rows with three columns each, " ..
       "and the %d releases it names have notes whose H1 names the same tag")
      :format(rows, #order))
