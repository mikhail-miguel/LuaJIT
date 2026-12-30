-- Keep the debt catalogue's counts true, and every open item triaged.
--
-- WHY THIS EXISTS
--   The catalogue (docs/audit/technical-debt.md) is the single source of truth
--   for what is broken (ADR-022). Its summary — "53 items, N open" — and the
--   same number quoted in docs/compat/03-state.md were, until stage 9, counted
--   by hand. A hand-counted number is the first thing to go stale, exactly like
--   the matrix counts that `tools/docs/readme.lua` reconciles for the README.
--   This is the same idea one document further in: the catalogue's own numbers
--   are derived from the catalogue and checked against the places that quote
--   them.
--
-- WHAT IT CHECKS
--   1. an item counts as open unless its heading carries a closing marker
--      ("[resolvido na N]", "[desvio declarado na 9]", ...). The marker is the
--      record: the evidence lives in the item's body;
--   2. every open item carries a triage line, `- **Triagem (etapa 9):** ...`,
--      whose first word is one of the three groups the stage defined:
--        execucao  — executable in this environment;
--        bloqueio  — blocked, with a reproducible proof in the item;
--        decisao   — waiting for the owner's decision, not to be worked around.
--      An untriaged item is an error: the queue would silently lose it;
--   3. the generated block matches the counts computed here;
--   4. the number quoted in docs/compat/03-state.md ("N débitos abertos")
--      matches too.
--
-- USAGE
--   tools/docs/debt.lua            -- check (exit 1 when stale)
--   tools/docs/debt.lua --write    -- rewrite the generated block
--   tools/docs/debt.lua --print    -- print the block, touch nothing

local root = (arg and arg[0] and arg[0]:match("^(.*)/tools/docs/debt%.lua$")) or ""
if root == "" then root = "." end

local catalogue = root .. "/docs/audit/technical-debt.md"
local state_path = root .. "/docs/compat/03-state.md"

local write, print_only = false, false
for _, a in ipairs(arg) do
  if a == "--write" then write = true
  elseif a == "--print" then print_only = true
  elseif a == "--check" then
  else
    io.stderr:write(string.format("debt: unknown argument %q\n", a))
    os.exit(2)
  end
end

local function slurp(path)
  local f = assert(io.open(path, "r"), "cannot open " .. path)
  local text = f:read("*a")
  f:close()
  return text
end

local text = slurp(catalogue)
local state = slurp(state_path)

------------------------------------------------------------------------------
-- 1. Walk the items.
------------------------------------------------------------------------------

-- The catalogue is written as one `## DEBT-NNN` section per item; everything
-- from a heading up to the next one belongs to that item. The item is parsed as
-- a block, not line by line, because the fields wrap ("**Criticidade:**" ending
-- a line with its value on the next one).
local items = {}
local current = nil
local function flush()
  if current then
    items[#items + 1] = current
    current = nil
  end
end
for line in (text .. "\n"):gmatch("([^\n]*)\n") do
  local id, title = line:match("^## (DEBT%-%d+) %— (.+)$")
  if id then
    flush()
    current = { id = id, title = title, body = {} }
  elseif current then
    current.body[#current.body + 1] = line
  end
end
flush()

for _, it in ipairs(items) do
  local body = table.concat(it.body, "\n")
  it.body = body
  -- Only a final bracket is a closing marker. Titles may contain other
  -- brackets (for example, an inline code span); those are not status markers.
  -- The catalogue normally formats the marker as `[resolvido na N]`, so the
  -- optional backtick is part of the match, not of the marker text.
  local marker = it.title:match("%[([^%]]+)%]`?%s*$")
  it.closed = marker ~= nil
  it.marker = marker
  -- The levels carry accents ("média", "crítica"), so they are matched as the
  -- literal strings they are; a byte-wise %a+ would stop at the accent and
  -- silently miscount the item.
  for _, level in ipairs({ "crítica", "alta", "média", "baixa" }) do
    if body:find("Criticidade:%*%*%s*" .. level) then it.crit = level end
  end
  it.triage = body:match("\n%- %*%*Triagem %(etapa 9%):%*%*%s*([^\n]+)")
end

------------------------------------------------------------------------------
-- 2. Count and validate.
------------------------------------------------------------------------------

local GROUP = { execucao = "executável", bloqueio = "bloqueado", decisao = "decisão" }
local problems = {}
local open, closed = 0, 0
local by_group = { execucao = 0, bloqueio = 0, decisao = 0 }
local open_by_crit = { crítica = 0, alta = 0, média = 0, baixa = 0 }

for _, it in ipairs(items) do
  if it.closed then
    closed = closed + 1
  else
    open = open + 1
    local group = it.triage and it.triage:match("^(%a+)")
    if not group then
      problems[#problems + 1] = it.id .. " has no `- **Triagem (etapa 9):**` line"
    elseif not GROUP[group] then
      problems[#problems + 1] = string.format(
        "%s: triage group %q is not one of execucao/bloqueio/decisao", it.id, group)
    else
      by_group[group] = by_group[group] + 1
    end
    if it.crit and open_by_crit[it.crit] then
      open_by_crit[it.crit] = open_by_crit[it.crit] + 1
    elseif not it.crit then
      problems[#problems + 1] = it.id .. " has no `Criticidade:` field"
    end
  end
end

if #problems > 0 then
  io.stderr:write("debt: the catalogue is not triaged:\n")
  for _, p in ipairs(problems) do io.stderr:write("  - " .. p .. "\n") end
  os.exit(1)
end

local total = #items

------------------------------------------------------------------------------
-- 3. Render the block and compare it with the catalogue.
------------------------------------------------------------------------------

local out = {}
local function emit(s) out[#out + 1] = s end
emit("| medida | valor |")
emit("|--------|-------|")
emit(string.format("| itens no catálogo | %d |", total))
emit(string.format("| fechados (marcador no título) | %d |", closed))
emit(string.format("| **abertos** | **%d** |", open))
emit(string.format("| abertos: executáveis | %d |", by_group.execucao))
emit(string.format("| abertos: bloqueados | %d |", by_group.bloqueio))
emit(string.format("| abertos: dependem de decisão | %d |", by_group.decisao))
emit("")
emit("| criticidade | abertos |")
emit("|-------------|---------|")
for _, level in ipairs({ "crítica", "alta", "média", "baixa" }) do
  emit(string.format("| %s | %d |", level, open_by_crit[level] or 0))
end
local block = table.concat(out, "\n")

if print_only then
  print(block)
  os.exit(0)
end

local START, ENDM = "<!-- debitos:start -->", "<!-- debitos:end -->"

local function replace_block(t, start_marker, end_marker, body)
  local s = t:find(start_marker, 1, true)
  if not s then return nil, "missing " .. start_marker end
  local _, ee = t:find(end_marker, s, true)
  if not ee then return nil, "missing " .. end_marker end
  return t:sub(1, s + #start_marker - 1) .. "\n" .. body .. "\n" .. end_marker .. t:sub(ee + 1)
end

local new_text, err = replace_block(text, START, ENDM, block)
if not new_text then
  io.stderr:write("debt: " .. catalogue .. ": " .. err .. "\n")
  os.exit(1)
end

------------------------------------------------------------------------------
-- 4. The number quoted in 03-state.md must agree.
------------------------------------------------------------------------------

local quoted = state:match("(%d+) débitos abertos")
if quoted and tonumber(quoted) ~= open then
  io.stderr:write(string.format(
    "debt: docs/compat/03-state.md says %s open debts, the catalogue has %d\n",
    quoted, open))
  os.exit(1)
end

if write then
  if new_text == text then
    print("debt: the catalogue block is already up to date")
  else
    local f = assert(io.open(catalogue, "w"))
    f:write(new_text)
    f:close()
    print("debt: rewrote the generated block in docs/audit/technical-debt.md")
  end
  os.exit(0)
end

if new_text ~= text then
  io.stderr:write("debt: docs/audit/technical-debt.md does not match its own counts\n")
  local a, b = {}, {}
  for line in text:gmatch("[^\n]*") do a[#a + 1] = line end
  for line in new_text:gmatch("[^\n]*") do b[#b + 1] = line end
  for i = 1, math.max(#a, #b) do
    if a[i] ~= b[i] then
      io.stderr:write(string.format("  line %d\n    committed: %s\n    generated: %s\n",
        i, a[i] or "", b[i] or ""))
      break
    end
  end
  io.stderr:write("debt: run `tools/docs/debt.lua --write` and commit the result\n")
  os.exit(1)
end

print(string.format(
  "debt: %d items, %d open (%d executable, %d blocked, %d decision), %d closed",
  total, open, by_group.execucao, by_group.bloqueio, by_group.decisao, closed))
