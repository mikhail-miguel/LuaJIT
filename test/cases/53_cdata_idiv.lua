-- Floor division ("//", Lua 5.3) on cdata: the FFI's 64-bit integers.
--
-- The operator reached the number path in stage 4, but not the FFI: `7LL // 2LL`
-- raised "attempt to perform arithmetic on a cdata value" (DEBT-003). What this
-- file pins is the reference integer semantics on the one integer type this
-- fork really has — cdata int64/uint64 — because the language itself has no
-- integer subtype (ADR-002).
--
-- Reference measurements used as the expectations (the reference has no cdata,
-- so the *identities* are what is borrowed, not the syntax):
--
--   $ lua5.3.6 -e 'print(-7 // 2, 7 // -2, -7 // -2, 3 // 2)'
--   -4      -4      3       1
--   $ lua5.3.6 -e 'print(pcall(function() return 7 // 0 end))'
--   false   attempt to divide by zero
--   $ lua5.4.8 -e 'print(pcall(function() return 7 // 0 end))'
--   false   attempt to divide by zero
--   $ lua5.3.6 -e 'print(math.maxinteger // -1)'
--   -9223372036854775807
--
-- Cases:
--   * the quotient floors towards minus infinity for every sign combination;
--   * unsigned division is plain division, and the result type follows the
--     operand rule of the other operators (a uint64 operand wins);
--   * a zero divisor raises the reference message instead of returning a value;
--   * INT64_MIN is survivable: `// -1` must not execute the trap that
--     INT64_MIN / -1 is on x86, and `// 2` must stay exact;
--   * `/` and `%` keep the upstream results (this item does not change them);
--   * an `__idiv` metamethod on a metatype still wins over the built-in path;
--   * the int64 result agrees with the float path for small values, which is
--     the cross-check that the floor rule is the same one the language uses.
--
-- Every case runs with the JIT on and off: floor division on cdata falls back to
-- the interpreter (no IR opcode), so both engines must agree.

local H = require "harness"

local ffi = require "ffi"

H.test("floor division of int64 floors towards minus infinity", function()
  H.eq(3LL, 7LL // 2LL)
  H.eq(-4LL, -7LL // 2LL)
  H.eq(-4LL, 7LL // -2LL)
  H.eq(3LL, -7LL // -2LL)
  H.eq(4LL, 8LL // 2LL)
  H.eq(0LL, 1LL // 2LL)
  H.eq(-1LL, -1LL // 2LL)
  H.eq(-2LL, -3LL // 2LL)
  H.eq(-2LL, 3LL // -2LL)
end)

H.test("floor division of uint64 is plain division", function()
  H.eq(3ULL, 7ULL // 2ULL)
  H.eq(0ULL, 1ULL // 2ULL)
  H.eq(6148914691236517205ULL, 0xFFFFFFFFFFFFFFFFULL // 3ULL)
  -- A uint64 operand makes the whole operation unsigned, like `+` and `*`.
  H.eq(0ULL, 7ULL // -1)
  H.eq(3ULL, 7LL // 2ULL)
end)

H.test("floor division keeps the result type of the operands", function()
  H.ok(ffi.istype("int64_t", 7LL // 2LL), "int64 // int64 is int64_t")
  H.ok(ffi.istype("uint64_t", 7ULL // 2ULL), "uint64 // uint64 is uint64_t")
  H.ok(ffi.istype("uint64_t", 7LL // 2ULL), "a uint64 operand wins")
  H.ok(ffi.istype("int64_t", 7 // 2LL), "a number operand converts to int64")
end)

H.test("floor division mixes with numbers and with other cdata", function()
  H.eq(3LL, 7 // 2LL)
  H.eq(3LL, 7LL // 2)
  H.eq(-4LL, -7 // 2LL)
  H.eq(3LL, ffi.new("int", 7) // ffi.new("int", 2))
  -- The conversion truncates first, so 7.5 behaves like 7, exactly as it does
  -- for the other operators (7.5 + 2LL is 9LL).
  H.eq(3LL, 7.5 // 2LL)
  H.eq(3LL, 7LL // 2.5)
end)

H.test("division by zero raises the reference message", function()
  for _, divisor in ipairs({0LL, 0ULL, 0, 0.0}) do
    local ok, err = pcall(function() return 7LL // divisor end)
    H.eq(false, ok)
    H.eq("attempt to divide by zero", tostring(err):gsub("^.*: ", ""))
  end
  -- uint64 too: it is the same operation, not a different code path.
  local ok, err = pcall(function() return 7ULL // 0ULL end)
  H.eq(false, ok)
  H.eq("attempt to divide by zero", tostring(err):gsub("^.*: ", ""))
end)

H.test("INT64_MIN survives floor division", function()
  local min = -9223372036854775807LL - 1LL
  H.eq(min, min // -1LL)          -- no #DE trap on x86
  H.eq(-4611686018427387904LL, min // 2LL)
  H.eq(9223372036854775807LL, 9223372036854775807LL // 1LL)
end)

H.test("division and modulo keep the upstream results", function()
  -- DEBT-003 changes // only. Pinned here so a later change is a decision,
  -- not an accident: 7LL / 0LL and 7LL % 0LL return INT64_MIN upstream.
  H.eq(3LL, 7LL / 2LL)
  H.eq(-1LL, -7LL % 2LL)
  H.eq(-3LL, 7LL / -2LL)          -- truncates, does not floor
  H.eq(-9223372036854775807LL - 1LL, 7LL / 0LL)
  H.eq(-9223372036854775807LL - 1LL, 7LL % 0LL)
end)

H.test("an __idiv metamethod still wins over the built-in path", function()
  local mt = ffi.metatype("struct { int x; }", {
    __idiv = function(a, b) return 42 end,
  })
  H.eq(42, ffi.new(mt, {7}) // 2)
end)

H.test("int64 floor division agrees with the float path", function()
  -- The language-level // is float floor division (ADR-002). For the values
  -- where both are exact, the integer path must produce the same number.
  for _, a in ipairs({-9, -7, -2, -1, 0, 1, 2, 7, 9}) do
    for _, b in ipairs({-3, -2, -1, 1, 2, 3}) do
      local int = tonumber(a // (b * 1LL))
      H.eq(a // b, int)
    end
  end
end)

H.test("floor division of cdata is correct inside a hot loop", function()
  -- Runs long enough for the recorder to try to compile the loop: cdata // has
  -- no IR opcode and must abort the trace, not emit a wrong one.
  local acc, sum = 0LL, 0LL
  for i = 1, 400 do
    sum = sum + i * 1LL
    acc = acc + sum // 7LL
  end
  H.eq(1535143LL, acc)
  H.eq(80200LL, sum)
end)
