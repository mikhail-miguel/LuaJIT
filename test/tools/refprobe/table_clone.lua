-- Probe: table.clone(), the same script under the origin and under this tree.
--
-- The reference here is not a Lua release -- table.clone() does not exist in
-- any of them -- but the fork the function comes from. Build it and diff the
-- two outputs:
--
--   git archive refs/remotes/fork/openresty_luajit2 | tar -x -C /tmp/lj2
--   make -C /tmp/lj2 -j$(nproc)
--   /tmp/lj2/src/luajit test/tools/refprobe/table_clone.lua > /tmp/ref.out
--   ./src/luajit        test/tools/refprobe/table_clone.lua > /tmp/fork.out
--   diff /tmp/ref.out /tmp/fork.out
--
-- Both builds obtain the function the way their own package does: through
-- `require "table.clone"`, which is how the OpenResty fork pre-registers its
-- table extensions. Every line is a fact about the clone, not a print of an
-- internal: shallow copy, metatable, sizes, keys, metamethod lookups, argument
-- checks and the JIT path.

local clone = require "table.clone"

local function show(x)
  if type(x) == "table" then return "table" end
  return tostring(x)
end

-- 1. What it returns.
print("1 type:", type(clone))

-- 2. A shallow copy: the nested table is the same object.
local nested = {a = 1}
local t = {nested, x = nested, 10, 20}
local c = clone(t)
print("2 shallow:", tostring(c[1] == nested), tostring(c.x == nested))

-- 3. The metatable: copied or not?
local mt = {__index = function() return "from-mt" end}
local withmt = setmetatable({}, mt)
print("3 metatable:", tostring(getmetatable(clone(withmt)) == mt),
      tostring(clone(withmt).missing))

-- 4. Sizes and contents, array and hash parts.
local big = {}
for i = 1, 100 do big[i] = i end
for i = 1, 100 do big["k" .. i] = i end
local bc = clone(big)
local sum, keys = 0, 0
for i = 1, 100 do sum = sum + bc[i] end
for k, v in pairs(bc) do keys = keys + 1 end
print("4 contents:", tostring(#bc), sum, keys)

-- 5. An empty table.
local e = clone({})
print("5 empty:", tostring(type(e)), tostring(next(e)))

-- 6. A table value in the hash part survives (the template duplicate used by
-- BC_TDUP nils those out; a clone must not).
local marker = {}
local holder = {key = marker}
print("6 table value:", tostring(clone(holder).key == marker))

-- 7. The clone is a new table, and writing to it leaves the original alone.
local orig = {1, 2, 3}
local copy = clone(orig)
copy[1] = "changed"
copy.extra = true
print("7 independent:", tostring(orig[1]), tostring(orig.extra), tostring(copy[1]))

-- 8. Argument checks: the message, and that a second argument is ignored.
local ok1, err1 = pcall(clone, 42)
local ok2, err2 = pcall(clone)
print("8 argcheck:", tostring(ok1), tostring(err1))
print("8 noargs:  ", tostring(ok2), tostring(err2))
print("8 twoargs: ", tostring(clone({}, "ignored") ~= nil))
-- The field appears once the module has been required, as in the origin.
print("8 field:   ", tostring(type(table.clone)), tostring(table.clone == clone))

-- 9. Metamethod lookups still work on the clone: the key cache is not marked
-- as "no metamethod here".
local flexible = clone({})
setmetatable(flexible, {__index = function(_, k) return "idx:" .. k end})
print("9 nomm:", flexible.anything)

-- 10. The JIT path: a hot loop keeps cloning, and the results stay right.
local under = {v = 1}
local last
for i = 1, 200 do last = clone(under) end
print("10 hot:", tostring(last.v), tostring(last == under))
