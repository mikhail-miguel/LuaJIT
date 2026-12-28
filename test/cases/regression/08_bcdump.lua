-- Bytecode dump format of this fork (`BCDUMP_VERSION`).
--
-- Stage 4 inserted the floor-division opcodes in the middle of the BCDEF table
-- (`src/lj_bc.h`), which renumbered every opcode after them, and the dump
-- version stayed 2. A dump produced by any earlier build was therefore accepted
-- and executed with the wrong numbering: a segmentation fault instead of an
-- error (DEBT-001, docs/audit/technical-debt.md). The version is now 0x80, as
-- the header of `src/lj_bcdump.h` has always demanded for private changes.
--
-- Stage 8 moved `BC_TBC` (Lua 5.4 to-be-closed variables) above the function
-- headers in BCDEF, because the dispatcher only gives a static dispatch slot to
-- opcodes below `BC_FUNCF` (DEBT-053). `BC_TBC` went from 107 to 99 and
-- `BC_FUNCF..BC_FUNCCW` moved from 99..106 to 100..107, so a dump written by an
-- earlier build of this fork that contains a `<close>` declaration would run
-- TBC as FUNCCW. The version is now 0x81 and the 0x80 dump is a fixture that
-- must keep failing to load.
--
-- Cases:
--   * a dump produced by the fork before the bump is refused, with an error that
--     names the chunk and says the bytecode is incompatible;
--   * a dump produced by upstream 2.1 before the fork is refused the same way;
--   * a current dump with the old version byte forced back is refused too, so
--     the guarantee does not depend on the embedded fixtures;
--   * a fresh dump round-trips through string.dump and load with the same
--     results and the same source name;
--   * a stripped dump round-trips and carries no source name of the original.

local H = require "harness"

-- Dumps produced before the bump, embedded as hex so the suite stays text.
-- Both were generated from the chunk below, the first by this fork at commit
-- e50b019, the second by upstream 2.1 at commit b82d612:
--
--   return function(a, b)
--     local t = {a, b, 2}
--     return function(x) return a * x + b + #t end
--   end

-- Dumped by the fork at e50b019, before the version bump.
local DUMP_FORK_BEFORE_BUMP = [[
1b4c4a02081040666978747572655f6f6c642e6c756143000103030000081303003001000024
01000130020100220102013002020015020200220102014f01020000c001c002c00000000000
00000061006200740078000009003e0102040002000613010338020000410001024101020236
030100350000804f030200000104000000000302010101020202610000076200000774000403
0000
]]

-- Dumped by this fork at df0ea15 (compat-7, `BCDUMP_VERSION` 0x80), before
-- `BC_TBC` moved below the function headers. The chunk was:
--
--   return function(a)
--     local x <close> = a
--     return 1
--   end
--
-- It contains `BC_TBC` with the old number, 107, which is `FUNCCW` today.
local DUMP_FORK_0x80_WITH_TBC = [[
1b4c4a80080c402f746d702f66782e6c75612e000103000100050e0103120100006b0100
002c020100350000804f020200067801010202026100000678000204001b030001000100
0304000536000000350000804f000200000404040000
]]

-- Dumped by upstream 2.1 at b82d612, the base of the fork.
local DUMP_UPSTREAM_BEFORE_BUMP = [[
1b4c4a02081040666978747572655f6f6c642e6c756143000103030000081303002d01000022
0100012d020100200102012d02020015020200200102014c01020000c001c002c00000000000
00000061006200740078000009003e01020400020006130103350200003e0001023e01020233
030100320000804c030200000104000000000302010101020202610000076200000774000403
0000
]]

local function bytes(hex)
  return (hex:gsub("[%s]", ""):gsub("%x%x", function(pair)
    return string.char(tonumber(pair, 16))
  end))
end

-- load() returns nil plus a message on a bad dump, it does not raise.
local function load_error(dump)
  local fn, err = load(dump, "=bcdump_fixture", "b")
  H.eq(nil, fn, "load must refuse the dump")
  H.ok(err ~= nil, "load must say why it refused")
  return tostring(err)
end

H.test("dump from the fork before the version bump is refused", function()
  local err = load_error(bytes(DUMP_FORK_BEFORE_BUMP))
  H.ok(err:find("incompatible bytecode", 1, true), "message: " .. err)
  H.ok(err:find("bcdump_fixture", 1, true), "message names the chunk: " .. err)
end)

H.test("dump from upstream before the version bump is refused", function()
  local err = load_error(bytes(DUMP_UPSTREAM_BEFORE_BUMP))
  H.ok(err:find("incompatible bytecode", 1, true), "message: " .. err)
end)

H.test("current dump with the old version byte is refused", function()
  local current = string.dump(function(a) return a + 1 end)
  H.eq(0x81, current:byte(4), "dump header carries the bumped version")
  local forged = current:sub(1, 3) .. "\2" .. current:sub(5)
  local err = load_error(forged)
  H.ok(err:find("incompatible bytecode", 1, true), "message: " .. err)
end)

H.test("dump with the pre-stage-8 opcode numbering is refused", function()
  -- Version 0x80 dump that contains BC_TBC as 107 (FUNCCW today).
  local err = load_error(bytes(DUMP_FORK_0x80_WITH_TBC))
  H.ok(err:find("incompatible bytecode", 1, true), "message: " .. err)
end)

H.test("current dump with the 0x80 version byte is refused", function()
  local current = string.dump(function(a) return a + 1 end)
  local forged = current:sub(1, 3) .. "\128" .. current:sub(5)
  local err = load_error(forged)
  H.ok(err:find("incompatible bytecode", 1, true), "message: " .. err)
end)

H.test("fresh dump round-trips with the same results and source name", function()
  local factory = assert(load([[
    return function(a, b)
      local total = a + b
      return function(x) return total * x // 3 end
    end
  ]], "@bcdump_case.lua"))()
  local loaded = assert(load(string.dump(factory), "=bcdump_fixture", "b"))
  H.eq("@bcdump_case.lua", debug.getinfo(loaded, "S").source,
    "source name survives the dump")
  for _, x in ipairs({1, 2, -2, 0}) do
    H.eq(factory(7, 5)(x), loaded(7, 5)(x), "x = " .. x)
  end
  H.eq(4, loaded(7, 5)(1))
  H.eq(-8, loaded(7, 5)(-2))
end)

H.test("stripped dump round-trips and carries no source name", function()
  local original = assert(load("return function() return 42 end",
    "@bcdump_case.lua"))()
  local loaded = assert(load(string.dump(original, true), "=bcdump_fixture", "b"))
  H.eq(42, loaded())
  H.neq("@bcdump_case.lua", debug.getinfo(loaded, "S").source,
    "stripped dump must not carry the original source name")
end)
