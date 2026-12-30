-- Probe: table.isempty() and table.nkeys(), the same script under the origin
-- and under this tree.
--
-- Like table.clone(), these are extensions of the OpenResty fork: no Lua
-- release has them, so the reference is the fork they come from.
--
--   git archive refs/remotes/fork/openresty_luajit2 | tar -x -C /tmp/lj2
--   make -C /tmp/lj2 -j$(nproc)
--   /tmp/lj2/src/luajit test/tools/refprobe/table_count.lua > /tmp/ref.out
--   ./src/luajit        test/tools/refprobe/table_count.lua > /tmp/fork.out
--   diff /tmp/ref.out /tmp/fork.out
--
-- What is pinned: nkeys() counts every key of the array part and of the node
-- part (holes included, so it is not `#`, which is only a border), isempty()
-- answers the same question as `nkeys(t) == 0`, both accept only a table, and
-- both still answer correctly in a hot loop.

local isempty = require "table.isempty"
local nkeys = require "table.nkeys"

-- 1. What they return.
print("1 types:", type(isempty), type(nkeys))

-- 2. nkeys() is not `#`: it counts holes in the array part too.
local holes = {1, 2, nil, 4}
print("2 holes:", nkeys(holes), #holes, isempty(holes))

-- 3. The four shapes: empty, array only, hash only, mixed.
local empty = {}
local arrayonly = {10, 20, 30}
local hashonly = {a = 1, b = 2}
local mixed = {1, 2, x = "a"}
print("3 empty:    ", nkeys(empty), isempty(empty))
print("3 array:    ", nkeys(arrayonly), isempty(arrayonly))
print("3 hash:     ", nkeys(hashonly), isempty(hashonly))
print("3 mixed:    ", nkeys(mixed), isempty(mixed))

-- 4. A table that had entries and lost them: nils in both parts.
local wasfull = {1, 2, 3, k = 1}
wasfull[1] = nil
wasfull.k = nil
print("4 shrunk:   ", nkeys(wasfull), isempty(wasfull))
wasfull[2] = nil
wasfull[3] = nil
print("4 emptied:  ", nkeys(wasfull), isempty(wasfull))

-- 5. A key whose value is false still counts: it is not nil.
print("5 false:", nkeys({a = false}), isempty({a = false}))

-- 6. Argument checks.
local ok1, err1 = pcall(nkeys, 42)
local ok2, err2 = pcall(isempty, "s")
local ok3, err3 = pcall(nkeys)
print("6 nkeys arg:  ", tostring(ok1), tostring(err1))
print("6 isempty arg:", tostring(ok2), tostring(err2))
print("6 noargs:     ", tostring(ok3), tostring(err3))

-- 7. The fields appear once the modules have been required.
print("7 fields:", type(table.isempty), type(table.nkeys),
      tostring(table.isempty == isempty), tostring(table.nkeys == nkeys))

-- 8. A hot loop: same answers with the JIT recording the calls.
local under = {1, 2, 3, a = 4}
local lastkeys, lastempty
for i = 1, 300 do lastkeys = nkeys(under); lastempty = isempty(under) end
print("8 hot:", lastkeys, tostring(lastempty))
local e2 = {}
for i = 1, 300 do lastempty = isempty(e2) end
print("8 hot empty:", tostring(lastempty), nkeys(e2))
