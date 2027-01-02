-- string.pack / string.unpack / string.packsize -- Lua 5.3 compatibility
-- (stage 3b).
--
-- Every expectation in this file was produced by a reference Lua 5.4.9 binary
-- before being recorded here: the same file runs unchanged under `lua5.4` and
-- under LuaJIT (ADR-011). Byte strings are compared as uppercase hex so that a
-- failure shows exactly which byte differs.
--
--   lua5.4 test/run.lua test/cases/53_strpack.lua
--   make test

local H = require "harness"

-- Uppercase hex rendering of a byte string, for readable diffs.
local function hex(s)
  return (s:gsub(".", function(c) return string.format("%02X", c:byte()) end))
end
H.hex = hex

-- A format with no prefix, and '=', mean *native* endianness. The expectations
-- in this file were measured on a little-endian host, so every native byte order
-- is written out and the target picks one; the portable half ('<' and '>') is
-- asserted byte for byte on every architecture. Without this the file would only
-- pass on one end and a big-endian port would be red for being correct -- which
-- is what the s390x port found (item 12b). The native order is derived from the
-- two explicit ones, so a build where '=' matches neither fails the "honour size
-- and endianness" test below instead of silently choosing an expectation.
local native_le = string.pack("i4", 1) == string.pack("<i4", 1)
local native_be = string.pack("i4", 1) == string.pack(">i4", 1)
local function either(le, be) return native_le and le or be end

H.test("53: string.pack is present with the reference surface", function()
  H.ok(H.has_fn(string, "pack"), "string.pack")
  H.ok(H.has_fn(string, "packsize"), "string.packsize")
  H.ok(H.has_fn(string, "unpack"), "string.unpack")
end)

H.test("53: fixed-size integers honour size and endianness", function()
  H.ok(native_le or native_be, "the native order is one of the two explicit ones")
  H.eq(either("01000000", "00000001"), hex(string.pack("i4", 1)))
  H.eq("00000001", hex(string.pack(">i4", 1)))
  H.eq("02010000", hex(string.pack("<i4", 258)))
  H.eq("FFFFFFFF", hex(string.pack("i4", -1)))
  H.eq("80", hex(string.pack("i1", -128)))
  H.eq("7F", hex(string.pack("i1", 127)))
  H.eq("FF", hex(string.pack("I1", 255)))
  H.eq("FFFF", hex(string.pack("H", 65535)))
  H.eq(either("010200", "010002"), hex(string.pack("bh", 1, 2)))
end)

H.test("53: signed and unsigned overflow are rejected", function()
  H.err(function() return string.pack("i1", 128) end, "integer overflow")
  H.err(function() return string.pack("i1", -129) end, "integer overflow")
  H.err(function() return string.pack("I1", 256) end, "unsigned overflow")
  H.err(function() return string.pack("I1", -1) end, "unsigned overflow")
  H.err(function() return string.pack("H", 65536) end, "unsigned overflow")
end)

H.test("53: 64-bit integer formats are 8 bytes on every platform", function()
  H.eq(8, string.packsize("j"))
  H.eq(8, string.packsize("J"))
  H.eq(either("0100000000000000", "0000000000000001"), hex(string.pack("j", 1)))
  -- -1 as an unsigned 64-bit value is all ones, as in the reference.
  H.eq("FFFFFFFFFFFFFFFF", hex(string.pack("J", -1)))
end)

H.test("53: the size_t format follows the pointer width", function()
  -- arm, ppc, mips and x86 are the 32-bit builds; the others carry 64-bit
  -- pointers. The x86 row entered the matrix in stage 34 (DEBT-037) and is what
  -- found this list incomplete: the library was right and the case was wrong.
  local size_of_size_t = ({arm = 4, ppc = 4, mips = 4, x86 = 4})[jit.arch] or 8
  H.eq(size_of_size_t, string.packsize("T"))
end)

H.test("53: integers wider than 8 bytes are sign extended", function()
  H.eq(string.rep("FF", 16), hex(string.pack("i16", -1)))
  H.eq(string.rep("00", 15) .. "01", hex(string.pack(">i16", 1)))
  H.eq(-1, (string.unpack("i16", string.pack("i16", -1))))
  H.err(function() return string.unpack("i16", string.rep("\255", 8) .. string.rep("\0", 8)) end,
        "does not fit into Lua Integer")
end)

H.test("53: floats and doubles use the native representation without a prefix", function()
  H.eq(either("0000C03F", "3FC00000"), hex(string.pack("f", 1.5)))
  H.eq(either("000000000000F83F", "3FF8000000000000"), hex(string.pack("d", 1.5)))
  H.eq(8, string.packsize("n"), "lua_Number is a double")
  H.near(1.5, (string.unpack("f", string.pack("f", 1.5))))
  H.near(1.5, (string.unpack("d", string.pack("d", 1.5))))
  H.near(0.1, (string.unpack("n", string.pack("n", 0.1))))
end)

H.test("53: f/d/n pack honours the endianness prefix", function()
  local cases = {
    -- format, value, little-endian hex, big-endian hex
    {"f", 1.5, "0000C03F", "3FC00000"},
    {"f", 0.1, "CDCCCC3D", "3DCCCCCD"},
    {"f", -1.5, "0000C0BF", "BFC00000"},
    {"f", -0.0, "00000080", "80000000"},
    {"f", math.huge, "0000807F", "7F800000"},
    {"d", 1.5, "000000000000F83F", "3FF8000000000000"},
    {"d", 0.1, "9A9999999999B93F", "3FB999999999999A"},
    {"d", 2.5, "0000000000000440", "4004000000000000"},
    {"d", -1.5, "000000000000F8BF", "BFF8000000000000"},
    {"d", -0.0, "0000000000000080", "8000000000000000"},
    {"d", math.huge, "000000000000F07F", "7FF0000000000000"},
  }
  for _, c in ipairs(cases) do
    H.eq(c[3], hex(string.pack("<" .. c[1], c[2])),
      "little-endian " .. c[1] .. " " .. tostring(c[2]))
    H.eq(c[4], hex(string.pack(">" .. c[1], c[2])),
      "big-endian " .. c[1] .. " " .. tostring(c[2]))
  end

  -- In this build lua_Number is a double, so "n" must match "d" byte for byte.
  H.eq(hex(string.pack("<d", 1.5)), hex(string.pack("<n", 1.5)))
  H.eq(hex(string.pack(">d", -1.5)), hex(string.pack(">n", -1.5)))
  H.eq(4, string.packsize("<f"))
  H.eq(4, string.packsize(">f"))
  H.eq(8, string.packsize("<d"))
  H.eq(8, string.packsize(">d"))
  H.eq(8, string.packsize("<n"))
  H.eq(8, string.packsize(">n"))
end)

H.test("53: f/d/n unpack honours the endianness prefix", function()
  local function unpack1(fmt, bytes)
    return (string.unpack(fmt, bytes))
  end

  H.eq(1.5, unpack1("<f", string.char(0x00, 0x00, 0xC0, 0x3F)))
  H.eq(1.5, unpack1(">f", string.char(0x3F, 0xC0, 0x00, 0x00)))
  H.eq(-1.5, unpack1("<f", string.char(0x00, 0x00, 0xC0, 0xBF)))
  H.eq(-1.5, unpack1(">f", string.char(0xBF, 0xC0, 0x00, 0x00)))
  H.eq(0, unpack1("<f", string.char(0x00, 0x00, 0x00, 0x80)))
  H.ok(1 / unpack1("<f", string.char(0x00, 0x00, 0x00, 0x80)) < 0,
       "sign of negative zero float")
  H.eq(math.huge, unpack1("<f", string.char(0x00, 0x00, 0x80, 0x7F)))
  H.eq(math.huge, unpack1(">f", string.char(0x7F, 0x80, 0x00, 0x00)))

  H.eq(1.5, unpack1("<d", string.char(0, 0, 0, 0, 0, 0, 0xF8, 0x3F)))
  H.eq(1.5, unpack1(">d", string.char(0x3F, 0xF8, 0, 0, 0, 0, 0, 0)))
  H.eq(-1.5, unpack1("<d", string.char(0, 0, 0, 0, 0, 0, 0xF8, 0xBF)))
  H.eq(-1.5, unpack1(">d", string.char(0xBF, 0xF8, 0, 0, 0, 0, 0, 0)))
  H.eq(0, unpack1("<d", string.char(0, 0, 0, 0, 0, 0, 0, 0x80)))
  H.ok(1 / unpack1("<d", string.char(0, 0, 0, 0, 0, 0, 0, 0x80)) < 0,
       "sign of negative zero double")
  H.eq(math.huge, unpack1("<d", string.char(0, 0, 0, 0, 0, 0, 0xF0, 0x7F)))
  H.eq(math.huge, unpack1(">d", string.char(0x7F, 0xF0, 0, 0, 0, 0, 0, 0)))

  -- Round-trips in both directions. 0.1 as a float is not the same double as
  -- the Lua literal 0.1, so compare it with a tolerance.
  for _, fmt in ipairs{"<f", ">f", "<d", ">d", "<n", ">n"} do
    H.eq(1.5, (string.unpack(fmt, string.pack(fmt, 1.5))))
    H.eq(-1.5, (string.unpack(fmt, string.pack(fmt, -1.5))))
  end
  H.near(0.1, (string.unpack("<f", string.pack("<f", 0.1))), 1e-6)
  H.near(0.1, (string.unpack(">f", string.pack(">f", 0.1))), 1e-6)
  H.eq(0.1, (string.unpack("<d", string.pack("<d", 0.1))))
  H.eq(0.1, (string.unpack(">d", string.pack(">d", 0.1))))

  -- A cross-endian decode must not silently return the original value.
  H.ok(unpack1(">f", string.pack("<f", 1.5)) ~= 1.5,
       "LE float decoded as BE")
  H.ok(unpack1("<d", string.pack(">d", 1.5)) ~= 1.5,
       "BE double decoded as LE")
end)

H.test("53: f/d/n respect prefix switches and alignment", function()
  H.eq("34123FC00000", hex(string.pack("<i2>f", 0x1234, 1.5)))
  H.eq("12340000C03F", hex(string.pack(">i2<f", 0x1234, 1.5)))
  H.eq("0000C03F4004000000000000", hex(string.pack("<f>d", 1.5, 2.5)))
  H.eq("3FC000000000000000000440", hex(string.pack(">f<d", 1.5, 2.5)))

  local i, f, pos = string.unpack("<i2>f", string.pack("<i2>f", 0x1234, 1.5))
  H.eq(0x1234, i)
  H.eq(1.5, f)
  H.eq(7, pos)

  local a, b, pos2 = string.unpack("<f>d", string.pack("<f>d", 1.5, 2.5))
  H.eq(1.5, a)
  H.eq(2.5, b)
  H.eq(13, pos2)

  -- Alignment padding must not interfere with the byte order.
  H.eq("010000000000C03F", hex(string.pack("<b!4f", 1, 1.5)))
  H.eq("010000003FC00000", hex(string.pack(">b!4f", 1, 1.5)))
  H.eq("01000000000000000000F83F", hex(string.pack("<b!4d", 1, 1.5)))
  H.eq("010000003FF8000000000000", hex(string.pack(">b!4d", 1, 1.5)))

  local b, f2, pos3 = string.unpack("<b!4f", string.pack("<b!4f", 1, 1.5))
  H.eq(1, b)
  H.eq(1.5, f2)
  H.eq(9, pos3)

  -- "=" and no prefix mean native order, not a fixed order.
  H.eq(hex(string.pack("f", 1.5)), hex(string.pack("=f", 1.5)))
  H.eq(hex(string.pack("d", 1.5)), hex(string.pack("=d", 1.5)))
  H.eq(either("0000C03F", "3FC00000"), hex(string.pack("=f", 1.5)))
  H.eq(either("000000000000F83F", "3FF8000000000000"),
       hex(string.pack("=d", 1.5)))
end)

H.test("53: fixed-size strings are padded, long ones are rejected", function()
  H.eq("616263", hex(string.pack("c3", "abc")))
  H.eq("616200", hex(string.pack("c3", "ab")), "short string is zero padded")
  H.err(function() return string.pack("c3", "abcd") end, "string longer than given size")
  H.err(function() return string.pack("c", "x") end, "missing size for format option 'c'")
  H.eq("ab\0\0", string.unpack("c4", "ab\0\0"))
end)

H.test("53: length-prefixed strings use the requested prefix size", function()
  H.eq("026869", hex(string.pack("s1", "hi")))
  H.eq("020000006869", hex(string.pack("<s4", "hi")))
  local text, position = string.unpack("s1", "\002hi!")
  H.eq("hi", text)
  H.eq(4, position, "position after the string body")
  H.err(function() return string.pack("s1", string.rep("x", 256)) end,
        "string length does not fit in given size")
end)

H.test("53: zero-terminated strings reject embedded zeros", function()
  H.eq("686900", hex(string.pack("z", "hi")))
  H.err(function() return string.pack("z", "a\0b") end, "string contains zeros")
  H.eq("hi", (string.unpack("z", "hi\0tail")))
  H.err(function() return string.unpack("z", "abc") end,
        "unfinished string for format 'z'")
end)

H.test("53: padding and alignment follow the reference layout", function()
  H.eq("010002", hex(string.pack("bxb", 1, 2)), "'x' emits one zero byte")
  H.eq(either("0100000002000000", "0100000000000002"),
    hex(string.pack("!4bi4", 1, 2)), "'!' aligns the next option")
  H.eq("01", hex(string.pack("!8Xib", 1)), "'X' aligns without emitting")
  H.err(function() return string.pack("X", 1) end, "invalid next option for option 'X'")
  H.err(function() return string.pack("!3i4", 1) end,
        "format asks for alignment not power of 2")
end)

H.test("53: packsize reports the fixed layout and rejects variable formats", function()
  H.eq(12, string.packsize("i4i8"))
  H.eq(0, string.packsize(""))
  H.eq(3, string.packsize("bbb"))
  H.eq(8, string.packsize("c8"))
  H.eq(1, string.packsize("x"))
  H.err(function() return string.packsize("z") end, "variable%-length format")
  H.err(function() return string.packsize("s") end, "variable%-length format")
end)

H.test("53: unpack returns every value plus the next position", function()
  local a, b, position = string.unpack("i4i4", string.pack("i4i4", 7, -9))
  H.eq(7, a)
  H.eq(-9, b)
  H.eq(9, position)
  local text, number, nextposition = string.unpack("c3i4", string.pack("c3i4", "ab", 9))
  H.eq("ab\0", text)
  H.eq(9, number)
  H.eq(8, nextposition)
  H.eq(5, select(2, string.unpack("i4", string.pack("i4", 1))))
end)

H.test("53: unpack honours an explicit or negative start position", function()
  local data = string.pack("i4i4", 1, 2)
  local second, position = string.unpack("i4", data, 5)
  H.eq(2, second)
  H.eq(9, position)
  H.eq(2, (string.unpack("i4", data, -4)))
  H.err(function() return string.unpack("i4", "abc", 5) end,
        "initial position out of string")
  H.err(function() return string.unpack("i4", "ab") end, "data string too short")
end)

H.test("53: invalid format options are rejected with the reference wording", function()
  H.err(function() return string.pack("q", 1) end, "invalid format option 'q'")
  H.err(function() return string.pack("i17", 1) end,
        "integral size %(17%) out of limits %[1,16%]")
  H.err(function() return string.pack("i0", 1) end, "out of limits")
end)

H.test("53: non-integral numbers are refused instead of truncated", function()
  -- Lua 5.1's string.format("%d", 1.5) truncates; packing must not, because it
  -- would silently corrupt serialized data. 5.3 wording is reused.
  H.err(function() return string.pack("i4", 1.5) end,
        "number has no integer representation")
  H.err(function() return string.pack("i1", 0/0) end,
        "number has no integer representation")
  H.err(function() return string.pack("j", 2^70) end,
        "number has no integer representation")
  H.eq(either("01000000", "00000001"), hex(string.pack("i4", 1.0)),
    "integral floats are fine")
end)

H.test("53: values round-trip exactly up to 2^53", function()
  for _, value in ipairs{0, 1, -1, 255, 256, -256, 65535, 2^31, -2^31, 2^32, 2^52, 2^53} do
    local packed = string.pack("j", value)
    H.eq(value, (string.unpack("j", packed)), "value " .. string.format("%.0f", value))
  end
  -- Above 2^53 a double cannot hold every integer; the reference behaviour
  -- here is "round to the nearest representable double", which is what
  -- LuaJIT does with its only numeric type (ADR-002, PARTIAL in the matrix).
  H.eq(2^60, (string.unpack("j", string.pack("j", 2^60))))
end)

H.test("53: packing is byte-identical to recording the same fields by hand", function()
  -- A small record: tag (1 byte), count (big endian 2 bytes), payload (s2),
  -- plus a trailing double. Building it with pack must match manual assembly.
  local packed = string.pack(">BH s2 d", 7, 300, "ab", 0.5)
  local manual = "\7" .. "\1\44" .. "\0\2ab" .. string.pack(">d", 0.5)
  H.eq(hex(manual), hex(packed))
  local tag, count, payload, number, position = string.unpack(">BHs2d", packed)
  H.eq(7, tag)
  H.eq(300, count)
  H.eq("ab", payload)
  H.near(0.5, number)
  H.eq(#packed + 1, position)
end)
