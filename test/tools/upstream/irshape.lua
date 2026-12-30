-- Read the shape of a trace's IR, for the upstream probes.
--
-- WHY THIS EXISTS
--   Three probes now need the same thing: the list of IR instructions of a
--   trace, with names and types. `jit.util.irnames` does not exist in this tree
--   and `-jdump` is not in the binary the probes run (`unknown luaJIT command`),
--   so the only portable source is `jit.util.traceir` plus the opcode names in
--   `jit.vmdef.irnames`. That was written three times by accident; it lives here
--   once.
--
-- WHAT TRACEIR RETURNS HERE
--   `jit.util.traceir(tr, idx)` in this tree returns `m, ot, op1, op2, prev`
--   (src/lib_jit.c): `m` is `lj_ir_mode[opcode]`, `ot` packs the opcode in the
--   high bits (`ot >> 8`) and the type in the low byte (`ot & 0x1f`, plus the
--   MARK/ISPHI/GUARD flags above it), and `op1`/`op2` are refs, already
--   un-biased, when the operand mode is a ref. A negative operand is a constant
--   (a ref below `REF_BIAS`), which is why negative values are printed as-is
--   instead of being looked up.
--
-- USAGE
--   local ir = dofile("test/tools/upstream/irshape.lua")   -- paths are repo-relative
--   if ir.available() then
--     local ops = ir.ops(trace)          -- nil when the trace does not exist
--     print(ir.format(ops))              -- one line per instruction
--     print(ir.counts(ops))              -- "12 op(s): CONV 1, TOBIT 2, ..."
--   end
--
--   The probes treat "not available" as a skip of the *shape* part only: the
--   verdict of the defect does not depend on it.

local M = {}

local TYPES = {
  "NIL", "FALSE", "TRUE", "LIGHTUD", "STR", "P32", "THREAD", "PROTO", "FUNC",
  "P64", "CDATA", "TAB", "UDATA", "FLOAT", "NUM", "I8", "U8", "I16", "U16",
  "INT", "U32", "I64", "U64", "SOFTFP",
}

local names

local function load_vmdef()
  local ok, vmd = pcall(require, "jit.vmdef")
  if ok then return vmd end
  -- The runner does not set LUA_PATH; the generated file is in the tree.
  local f = loadfile("src/jit/vmdef.lua")
  if not f then return nil end
  local ok2, t = pcall(f)
  return ok2 and t or nil
end

function M.available()
  local ok, ju = pcall(require, "jit.util")
  if not (ok and ju.traceir) then return false end
  local vmd = load_vmdef()
  if not (vmd and vmd.irnames) then return false end
  if not names then
    names = {}
    local s = vmd.irnames
    for i = 0, #s / 6 - 1 do
      names[i] = (s:sub(i * 6 + 1, i * 6 + 6):gsub("%s+$", ""))
    end
  end
  return true
end

function M.type_name(ty)
  return TYPES[(ty % 32) + 1] or ("T" .. (ty % 32))
end

-- ops(trace) -> { { i=, name=, ty=, op1=, op2= }, ... } or nil
function M.ops(tr)
  if not M.available() or type(tr) ~= "number" or tr < 0 then return nil end
  local ju = require "jit.util"
  local out, n = {}, 0
  while true do
    local m, ot, op1, op2 = ju.traceir(tr, n)
    if not ot then break end
    out[n] = {
      i = n,
      name = names[math.floor(ot / 256)] or ("op" .. math.floor(ot / 256)),
      ty = ot % 32,
      op1 = op1,
      op2 = op2,
    }
    n = n + 1
  end
  if n == 0 then return nil end
  return out
end

-- counts(ops) -> "40 ins: ADD 6, CONV 1, TOBIT 2 (INT 12, NUM 5)"
function M.counts(ops)
  if not ops then return "sem IR" end
  local by_name, by_type, order = {}, {}, {}
  for i = 0, #ops do
    local o = ops[i]
    if not by_name[o.name] then
      by_name[o.name] = 0
      order[#order + 1] = o.name
    end
    by_name[o.name] = by_name[o.name] + 1
    by_type[o.ty] = (by_type[o.ty] or 0) + 1
  end
  table.sort(order)
  local parts = {}
  for _, name in ipairs(order) do
    parts[#parts + 1] = ("%s %d"):format(name, by_name[name])
  end
  local types = {}
  for ty = 0, 31 do
    if by_type[ty] then
      types[#types + 1] = ("%s %d"):format(M.type_name(ty), by_type[ty])
    end
  end
  return ("%d ins: %s (%s)"):format(#ops + 1, table.concat(parts, ", "),
                                    table.concat(types, ", "))
end

-- format(ops [, first, last]) -> one line per instruction
function M.format(ops, first, last)
  if not ops then return "  (sem IR)" end
  first = first or 0
  last = math.min(last or #ops, #ops)
  local lines = {}
  for i = first, last do
    local o = ops[i]
    local function ref(r)
      if r >= 0 then
        local t = ops[r]
        return t and ("%s#%d"):format(t.name, r) or ("#%d"):format(r)
      end
      return tostring(r)  -- constant ref (negative): printed raw
    end
    lines[#lines + 1] = ("  [%02d] %-8s %-4s %s %s"):format(
      i, o.name, M.type_name(o.ty), ref(o.op1), ref(o.op2))
  end
  return table.concat(lines, "\n")
end

-- mcode_text(trace [, max_lines [, from]]) -> { "addr: instrução", ... }, or nil
--
-- `-jdump` is not in the binary the probes run, but the pieces dump.lua uses are:
-- `jit.util.tracemc` for the code and `src/jit/dis_<arch>.lua` for the decoder.
-- The decoder is a file in the tree, not a module on `package.path`, so it is
-- loaded with `loadfile` (the probes run from the repository root).
function M.mcode_text(tr, max_lines, from)
  local ok, ju = pcall(require, "jit.util")
  if not (ok and ju.tracemc) or type(tr) ~= "number" then return nil end
  local mcode, addr = ju.tracemc(tr)
  if not (mcode and addr) or #mcode < 4 then return nil end
  -- `src/jit/dis_x64.lua` is a wrapper: it finds `dis_x86` by looking at the
  -- chunk name it was loaded with (`...`), which `loadfile` does not provide, so
  -- the tree's `src/` goes on `package.path` for the `require` and comes off
  -- again right away (`jit.dis_arm64` stands alone, but `jit.dis_x64` does not).
  local saved = package.path
  package.path = "src/?.lua;" .. saved
  local ok2, dis = pcall(require, "jit.dis_" .. tostring(jit.arch))
  package.path = saved
  if not (ok2 and type(dis) == "table" and dis.create) then return nil end
  if addr < 0 then addr = addr + 2^32 end
  local lines = {}
  local ctx = dis.create(mcode, addr, function(s) lines[#lines + 1] = s end)
  ctx.hexdump = 0
  from = from or 0
  if from < 0 or from >= #mcode then from = 0 end
  local ok3 = pcall(ctx.disass, ctx, from, #mcode - from)
  if not ok3 or #lines == 0 then return nil end
  if max_lines and #lines > max_lines then
    local cut = {}
    for i = 1, max_lines do cut[i] = lines[i] end
    cut[max_lines + 1] = ("  ... (%d linhas omitidas)"):format(#lines - max_lines)
    return cut
  end
  return lines
end

return M
