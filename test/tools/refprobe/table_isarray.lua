-- Probe: table.isarray(), the same script under the origin and under this tree.
--
-- Extension of the OpenResty fork, like table.clone()/table.nkeys(): the
-- reference is the fork, not a Lua release.
--
--   git archive refs/remotes/fork/openresty_luajit2 | tar -x -C /tmp/lj2
--   make -C /tmp/lj2 -j$(nproc)
--   /tmp/lj2/src/luajit test/tools/refprobe/table_isarray.lua > /tmp/ref.out
--   ./src/luajit        test/tools/refprobe/table_isarray.lua > /tmp/fork.out
--   diff /tmp/ref.out /tmp/fork.out
--
-- What "pure array-like" means in the origin, measured rather than guessed: the
-- array part is integer-keyed by construction, so only the node part is
-- examined, and a key there must be an integral number. That means *holes do
-- not matter* -- {[3]=3, [5]=5} is an array -- and negative or zero integral
-- keys do not matter either; a fractional key, a string key, a boolean key or a
-- table key makes it false. Empty tables are arrays. The lines below pin each
-- of those, because the name suggests contiguity and the implementation does
-- not check it.

local isarray = require "table.isarray"

local function report(label, t)
  print(label, tostring(isarray(t)))
end

-- 1. What it returns, and the three examples from the origin's README.
print("1 type:", type(isarray))
report("1 readme list:", {"a", true, 3.14})
report("1 readme hash:", {dog = 3})
report("1 readme empty:", {})

-- 2. Holes are not a problem: the array part is integer-keyed by construction.
report("2 array hole:", {"a", nil, true, 3.14})
report("2 node holes:", {[3] = 3, [5] = 5})
report("2 node single:", {[2] = 2})

-- 3. Integral float keys pass, fractional ones do not.
report("3 int key:", {[3] = "a"})
report("3 float integral:", {[5.0] = "a"})
report("3 float fractional:", {[5.3] = 4})
report("3 float big:", {[2 ^ 31] = 1})
report("3 float huge:", {[2 ^ 53] = 1})

-- 4. Zero and negative integral keys: still integral numbers, so still "array"
-- by the rule above. Pinned because it surprises.
report("4 zero key:", {[0] = 0})
report("4 negative key:", {[-1] = 1})
report("4 negative float:", {[-3.0] = 1})
report("4 negative fractional:", {[-3.5] = 1})

-- 5. Non-integer keys of every other type.
report("5 string key:", {["1"] = 3, ["2"] = 4})
report("5 word key:", {["dog"] = 3})
report("5 boolean key:", {[true] = 1})
report("5 mixed:", {"dog", "cat", true, ["bird"] = 3})

-- 6. Empty but with hash capacity allocated.
local new = require "table.new"
report("6 sized empty:", new(0, 20))

-- 7. The argument check.
local ok, err = pcall(isarray, 42)
print("7 argcheck:", tostring(ok), tostring(err))
-- 8. The field appears once the module has been required.
print("8 field:", type(table.isarray), tostring(table.isarray == isarray))

-- 9. A hot loop keeps answering, with the recorder's guard in the way.
local intkeys = {1, 2, 3}
local strkeys = {a = 1}
local last1, last2
for i = 1, 300 do last1 = isarray(intkeys); last2 = isarray(strkeys) end
print("9 hot:", tostring(last1), tostring(last2), tostring(isarray{}))
