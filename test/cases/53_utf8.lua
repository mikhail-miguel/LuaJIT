-- utf8 library -- Lua 5.3 compatibility (stage 3).
--
-- Lua 5.3 added a `utf8` library; 5.4 extended it with the `lax` argument.
-- The port follows lutf8lib.c of Lua 5.4.9 exactly, so this file records the
-- reference semantics, including error messages.
--
-- The file has no dependency beyond the harness, so it can also be executed by
-- a reference Lua 5.4 binary to prove the expectations are the real ones:
--   lua5.4 test/run.lua test/cases/53_utf8.lua

local H = require "harness"

H.test("53: utf8 library is present with the reference surface", function()
  H.ok(H.has_lib("utf8"), "global utf8 table")
  for _, name in ipairs{"char", "codes", "codepoint", "len", "offset"} do
    H.ok(H.has_fn(utf8, name), "utf8." .. name)
  end
  H.eq("string", type(utf8.charpattern))
  local reference_text = "[\0-\127\194-\253][\128-\191]*"
  local escaped_text = "[%z\1-\127\194-\253][\128-\191]*"
  H.ok(utf8.charpattern == reference_text or utf8.charpattern == escaped_text,
       "Lua 5.4 range with literal or escaped NUL")
end)

H.test("53: utf8.char encodes single code points", function()
  H.eq("A", utf8.char(65))
  H.eq("\127", utf8.char(0x7F))          -- last 1-byte
  H.eq("\194\128", utf8.char(0x80))      -- first 2-byte
  H.eq("\223\191", utf8.char(0x7FF))     -- last 2-byte
  H.eq("\224\160\128", utf8.char(0x800)) -- first 3-byte
  H.eq("\239\191\191", utf8.char(0xFFFF))
  H.eq("\240\144\128\128", utf8.char(0x10000))
  H.eq("\244\143\191\191", utf8.char(0x10FFFF))
  H.eq("\0", utf8.char(0), "NUL is a normal code point")
end)

H.test("53: utf8.char accepts several code points and no code point", function()
  H.eq("", utf8.char(), "no argument yields the empty string")
  H.eq("Hi", utf8.char(72, 105))
  H.eq("h\195\169!", utf8.char(0x68, 0xE9, 0x21))
  H.eq(6, #utf8.char(0x10FFFF, 0x80), "4-byte plus 2-byte")
end)

H.test("53: utf8.char rejects values outside the encoding range", function()
  H.err(function() return utf8.char(0x80000000) end, "value out of range")
  H.err(function() return utf8.char(-1) end, "value out of range")
  -- 5.2 allows the extended (non-Unicode) range up to 0x7FFFFFFF, as the
  -- reference implementation does.
  H.eq(6, #utf8.char(0x7FFFFFFF))
end)

H.test("53: utf8.char rejects non-numeric arguments", function()
  H.err(function() return utf8.char("x") end, "number expected")
  H.err(function() return utf8.char(65, nil) end, "number expected")
end)

H.test("53: utf8.len counts characters, not bytes", function()
  H.eq(0, utf8.len(""))
  H.eq(5, #"hello")
  H.eq(5, utf8.len("hello"))
  H.eq(5, utf8.len("h\195\169llo"), "one 2-byte character")
  H.eq(3, utf8.len("\226\130\172\226\130\172\226\130\172"), "three 3-byte")
  H.eq(2, utf8.len("\240\159\152\128!"), "one 4-byte plus ASCII")
end)

H.test("53: utf8.len honours i and j, including negative indexes", function()
  H.eq(3, utf8.len("hello", 1, 3))
  H.eq(2, utf8.len("hello", 4))
  H.eq(2, utf8.len("hello", -2))
  H.eq(1, utf8.len("hello", 2, 2))
  -- counting starts at i: a character that starts before i is not counted
  local s = "h\195\169llo"
  H.eq(4, utf8.len(s, 2), "starts on the first byte of a 2-byte character")
  -- i may point just past the end: it is decremented before the check, so 4
  -- is accepted and the count is zero; 5 is not.
  H.eq(0, utf8.len("abc", 4))
  H.err(function() return utf8.len("abc", 5) end, "initial position out of bounds")
  H.err(function() return utf8.len("abc", 0) end, "initial position out of bounds")
  H.err(function() return utf8.len("abc", 1, 4) end, "final position out of bounds")
end)

H.test("53: utf8.len returns nil plus the offending position", function()
  local n, pos = utf8.len("ab\255cd")
  H.eq(nil, n, "invalid byte yields nil")
  H.eq(3, pos, "position of the invalid sequence, 1-based")
  local n2, pos2 = utf8.len("\224\160")
  H.eq(nil, n2, "truncated sequence is invalid")
  H.eq(1, pos2)
end)

H.test("53: utf8.len rejects overlong and surrogate sequences in strict mode", function()
  -- Overlong encoding of '/' (0x2F): C0 AF
  H.eq(nil, (utf8.len("\192\175")))
  -- UTF-8 encoding of a surrogate (0xD800): ED A0 80
  H.eq(nil, (utf8.len("\237\160\128")))
  -- ... but the lax mode of 5.4 accepts them, as the reference does.
  H.eq(1, utf8.len("\237\160\128", 1, -1, true))
end)

H.test("53: utf8.codepoint returns the code point of every character", function()
  H.eq(104, utf8.codepoint("h"))
  H.eq(233, utf8.codepoint("h\195\169", 2), "second character")
  -- j defaults to i, not to the end of the string (5.3/5.4 reference).
  H.eq(1, select("#", utf8.codepoint("abc")), "only the first character")
  local a, b, c = utf8.codepoint("abc", 1, -1)
  H.eq(97, a)
  H.eq(98, b)
  H.eq(99, c)
  H.eq(1, select("#", utf8.codepoint("h\195\169llo", 2, 3)),
      "a 2-byte character occupies 2..3, so only one character starts there")
  local x, y = utf8.codepoint("h\195\169llo", 2, 4)
  H.eq(233, x)
  H.eq(108, y)
end)

H.test("53: utf8.codepoint honours negative indexes and empty ranges", function()
  H.eq(111, utf8.codepoint("hello", -1))
  local n = select("#", utf8.codepoint("hello", 3, 2))
  H.eq(0, n, "empty interval returns no values")
  H.eq(0, select("#", utf8.codepoint("", 1, 0)))
end)

H.test("53: utf8.codepoint errors on invalid sequences and bounds", function()
  H.err(function() return utf8.codepoint("\255") end, "invalid UTF%-8 code")
  H.err(function() return utf8.codepoint("abc", 0) end, "out of bounds")
  H.err(function() return utf8.codepoint("abc", 1, 4) end, "out of bounds")
end)

H.test("53: utf8.offset finds the byte index of the n-th character", function()
  local s = "h\195\169llo"          -- h(1) e-acute(2,3) l(4) l(5) o(6)
  H.eq(1, utf8.offset(s, 1))
  H.eq(2, utf8.offset(s, 2))
  H.eq(4, utf8.offset(s, 3))
  H.eq(6, utf8.offset(s, 5))
  H.eq(7, utf8.offset(s, 6), "index after the last character")
  H.eq(nil, utf8.offset(s, 7), "too far")
end)

H.test("53: utf8.offset counts backwards with negative n", function()
  local s = "h\195\169llo"
  H.eq(6, utf8.offset(s, -1))
  H.eq(5, utf8.offset(s, -2))
  H.eq(2, utf8.offset(s, -4))
  H.eq(nil, utf8.offset(s, -6), "before the first character")
  -- n = 0: beginning of the sequence containing position i
  H.eq(2, utf8.offset(s, 0, 3), "inside a 2-byte character")
  H.eq(4, utf8.offset(s, 0, 4))
end)

H.test("53: utf8.offset rejects a continuation byte as starting point", function()
  H.err(function() return utf8.offset("h\195\169llo", 1, 3) end,
        "initial position is a continuation byte")
  H.err(function() return utf8.offset("abc", 1, 0) end, "position out of bounds")
  H.err(function() return utf8.offset("abc", 1, 5) end, "position out of bounds")
end)

H.test("53: utf8.codes iterates positions and code points", function()
  local positions, codes = {}, {}
  for p, c in utf8.codes("h\195\169llo") do
    positions[#positions+1] = p
    codes[#codes+1] = c
  end
  H.eq("1,2,4,5,6", table.concat(positions, ","))
  H.eq("104,233,108,108,111", table.concat(codes, ","))
  local n = 0
  for _ in utf8.codes("") do n = n + 1 end
  H.eq(0, n, "empty string iterates zero times")
end)

H.test("53: utf8.codes rejects invalid input before iterating", function()
  H.err(function() return utf8.codes("\128abc") end, "invalid UTF%-8 code")
  -- A malformed sequence in the middle fails when the iterator reaches it.
  local it, s = utf8.codes("ab\255")
  H.eq(1, (it(s, 0)), "first character is fine")
  H.err(function() return it(s, 2) end, "invalid UTF%-8 code")
end)

H.test("53: utf8.char and utf8.codepoint round-trip", function()
  for _, cp in ipairs{0, 1, 0x7F, 0x80, 0x7FF, 0x800, 0xFFFF, 0x10000, 0x10FFFF} do
    local s = utf8.char(cp)
    H.eq(cp, utf8.codepoint(s), "code point " .. cp)
    H.eq(1, utf8.len(s), "one character for " .. cp)
  end
end)

H.test("53: utf8.charpattern matches exactly one character", function()
  -- The pattern is documented as "[\\0-\x7F\xC2-\xFD][\x80-\xBF]*".
  local pat = utf8.charpattern
  local function eat(cp)
    local rest, n = utf8.char(cp):gsub(pat, "")
    return #rest, n
  end
  local rest, count = eat(0)
  H.eq(0, rest)
  H.eq(1, count)
  local binary = "\0a\0\0\195\169\0"
  local matches = {}
  for c in binary:gmatch(pat) do matches[#matches+1] = c end
  H.eq(6, #matches)
  H.eq(binary, table.concat(matches))
  H.eq("######", (binary:gsub(pat, "#")))
  H.eq(nil, ("\128"):match(pat))
  H.eq(nil, ("\254"):match(pat))
  H.eq(0, (eat(0x41)), "ASCII")
  H.eq(0, (eat(0xE9)), "2-byte")
  H.eq(0, (eat(0x20AC)), "3-byte")
  H.eq(0, (eat(0x1F600)), "4-byte")
  local n = 0
  for _ in ("h\195\169llo"):gmatch(pat) do n = n + 1 end
  H.eq(5, n, "one match per character")
end)

H.test("53: utf8 is a real library, not a base function", function()
  H.eq(nil, rawget(_G, "utf8len"))
  H.eq(nil, rawget(_G, "utf8char"))
  -- Requiring it again returns the same table (it is loaded at startup).
  H.eq(utf8, require "utf8")
end)
