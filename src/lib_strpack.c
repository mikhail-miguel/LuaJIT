/*
** string.pack / string.unpack / string.packsize -- Lua 5.3 binary packing.
** Copyright (C) 2005-2026 Mike Pall. See Copyright Notice in luajit.h
**
** Ported from Lua 5.4.9 lstrlib.c (Copyright (C) 1994-2024 Lua.org, PUC-Rio;
** see the copyright notice in lua.h). Behaviour, format options, alignment
** rules and error messages follow the reference implementation so that data
** written by Lua 5.3/5.4 and by this library are byte-identical.
**
** Why a separate compilation unit: the three functions are a self-contained
** format interpreter of a few hundred lines. Keeping them out of lib_string.c
** leaves the hot string functions (find, gsub, format) untouched, and they are
** registered as ordinary C functions because format parsing is not a hot path
** (the reference implementation does the same).
**
** Integer model (see docs/compat/04-decisions.md, ADR-002 and ADR-013).
** LuaJIT stores every number as a double, so there is no integer subtype. The
** packed format still speaks 64-bit two's complement integers, which is what
** makes the output identical to a 64-bit PUC Lua:
**   * writing: the Lua number is required to be integral (a fractional argument
**     is an error, as in 5.3) and is checked against the range of the format
**     size, then written as its exact 64-bit pattern;
**   * reading: the bytes are assembled in a uint64_t and converted to double,
**     which is exact up to 2^53 and rounded above that. This is the only lossy
**     corner and it is recorded as PARTIAL in the inventory (LUA53-STRING-PACK).
** Everything up to 2^53 -- the whole realistic range for a double-based
** runtime -- round-trips exactly.
*/

#define LUA_LIB

#include <limits.h>
#include <string.h>

#include "lua.h"
#include "lauxlib.h"

#include "lj_def.h"
#include "lib_strpack.h"

/* Largest buffer the size arithmetic is allowed to produce, so that
** "packsize" and the alignment computation can never overflow size_t.
*/
#define STRPACK_MAXSIZE	((size_t)INT_MAX)

/* Size of the integer we write and read: always 64 bits. PUC Lua 5.3+ has a
** 64-bit lua_Integer on every platform, and keeping it fixed here makes the
** serialized form portable between 32-bit and 64-bit builds.
*/
#define STRPACK_INTSIZE	8

/* Maximum size accepted for the "i", "I" and "s" format options. */
#define STRPACK_MAXINTSIZE	16

/* Byte used to fill alignment padding, same as the reference. */
#define STRPACK_PADBYTE	'\0'

/* Read at most "size" bytes of a little/big endian integer into a uint64_t.
** The caller has already checked that the bytes exist.
*/
static uint64_t strpack_readbits(const char *data, int islittle, int size)
{
  int limit = size < STRPACK_INTSIZE ? size : STRPACK_INTSIZE, i;
  uint64_t bits = 0;
  for (i = limit - 1; i >= 0; i--)
    bits = (bits << 8) | (uint64_t)(unsigned char)data[islittle ? i : size - 1 - i];
  return bits;
}

/* Write the low "size" bytes of "bits" in the requested endianness. Sizes
** larger than 8 bytes are sign-extended when the value is negative, which is
** what the reference does for its 16-byte integer formats.
*/
static void strpack_writebits(char *dest, uint64_t bits, int islittle, int size, int negative)
{
  int i;
  for (i = 0; i < size; i++) {
    dest[islittle ? i : size - 1 - i] = (char)(unsigned char)(bits & 0xFF);
    bits >>= 8;
  }
  if (negative && size > STRPACK_INTSIZE)
    for (i = STRPACK_INTSIZE; i < size; i++)
      dest[islittle ? i : size - 1 - i] = (char)0xFF;
}

/* Reject a number that is not a whole number. The reference raises the 5.3
** message; accepting 3.5 and silently packing 3 would corrupt data, so this
** is deliberately strict.
*/
static void strpack_checkintegral(lua_State *L, int arg, double value)
{
  /* The int64 cast is undefined outside its range, and the architectures
  ** differ there: x86-64 yields INT64_MIN (so the round trip below refuses the
  ** value), while loongarch64 yields a leftover pattern that can compare equal
  ** and let the value through -- the range check has to come first. NaN fails
  ** both comparisons.
  */
  if (!(value >= -9223372036854775808.0 && value < 9223372036854775808.0) ||
      value - (double)(int64_t)value != 0.0)
    luaL_argerror(L, arg, "number has no integer representation");
}

/* 2^exponent as a double, for the range limits below. Kept as a loop instead
** of a shift because the result must be a double, and because exponents up to
** 64 are past what "1 << n" can express on a 32-bit int.
*/
static double strpack_pow2(int exponent)
{
  double value = 1.0;
  while (exponent-- > 0) value *= 2.0;
  return value;
}

/* Check that "value" fits the range of a signed or unsigned integer with
** "size" bytes and return it as a 64-bit two's complement pattern. Sizes above
** 8 accept the whole int64 range; smaller sizes are range checked here, with
** the same messages the reference uses.
*/
static uint64_t strpack_checkrange(lua_State *L, int arg, double value, int size, int issigned)
{
  uint64_t bits;
  strpack_checkintegral(L, arg, value);
  if (issigned) {
    if (size < STRPACK_INTSIZE) {
      double limit = strpack_pow2(size * 8 - 1);  /* 2^(bits-1) */
      luaL_argcheck(L, -limit <= value && value < limit, arg, "integer overflow");
    } else {
      luaL_argcheck(L, value >= -9223372036854775808.0 && value < 9223372036854775808.0,
                    arg, "integer overflow");
    }
    return value < 0 ? (uint64_t)(int64_t)value : (uint64_t)value;
  }
  /* Unsigned formats accept a negative Lua number and write its two's
  ** complement pattern, exactly like the reference (which casts the value to
  ** lua_Unsigned). Only the bytes that do not fit are an error.
  */
  luaL_argcheck(L, value >= -9223372036854775808.0 && value < 9223372036854775808.0,
                arg, "unsigned overflow");
  bits = value < 0 ? (uint64_t)(int64_t)value : (uint64_t)value;
  if (size < STRPACK_INTSIZE)
    luaL_argcheck(L, bits < (uint64_t)1 << (size * 8), arg, "unsigned overflow");
  return bits;
}

/* -- Format description -------------------------------------------------- */

/* Every format character maps to one of these kinds. Kpadding, Kpaddalign and
** Knop produce no value; Kstring and Kzstr have a length that is only known
** from the data, so they are rejected by "packsize".
*/
typedef enum StrPackKind {
  STRPACK_SINT,      /* signed integer */
  STRPACK_UINT,      /* unsigned integer */
  STRPACK_FLOAT,     /* C float */
  STRPACK_NUMBER,    /* lua_Number */
  STRPACK_DOUBLE,    /* C double */
  STRPACK_FIXEDSTR,  /* c[n]: exactly n bytes */
  STRPACK_PREFSTR,   /* s[n]: length prefix plus bytes */
  STRPACK_ZEROSTR,   /* z: zero terminated */
  STRPACK_PADDING,   /* x: one pad byte */
  STRPACK_ALIGNONLY, /* X: alignment of the next option only */
  STRPACK_NOTHING    /* space, '<', '>', '=', '!': configuration only */
} StrPackKind;

/* Parsing state: the state being packed into double, endianness and the
** maximum alignment requested by the last '!' option.
*/
typedef struct StrPackState {
  lua_State *state;   /* for error reporting */
  int islittle;       /* 1 = little endian output */
  int maxalign;       /* maximum alignment, 1 until '!' is seen */
} StrPackState;

/* Native endianness of the build machine: byte 0 is 1 on little endian. */
static const union { int probe; char first; } strpack_native = { 1 };

/* Copy "size" bytes from "src" to "dest", reversing them when the requested
** endianness differs from the native one. Byte-wise, so it also works for
** unaligned destinations and for IEEE 754 float/double bit patterns.
*/
static void strpack_copywithendian(char *dest, const char *src, int size, int islittle)
{
  int i;
  if (islittle == strpack_native.first)
    memcpy(dest, src, (size_t)size);
  else
    for (i = 0; i < size; i++)
      dest[i] = src[size - 1 - i];
}

static int strpack_isdigit(int c)
{
  return c >= '0' && c <= '9';
}

/* Read a decimal numeral from the format string, or return "defaultvalue"
** when the next character is not a digit. The bound in the loop keeps the
** accumulation from overflowing while a malformed format is being rejected.
*/
static int strpack_getnum(const char **format, int defaultvalue)
{
  int value;
  if (!strpack_isdigit(**format)) return defaultvalue;
  value = 0;
  do {
    value = value * 10 + (*(*format)++ - '0');
  } while (strpack_isdigit(**format) && value <= ((int)STRPACK_MAXSIZE - 9) / 10);
  return value;
}

/* Like strpack_getnum, but the result must be a usable integral size. */
static int strpack_getnumlimit(StrPackState *packstate, const char **format, int defaultvalue)
{
  int size = strpack_getnum(format, defaultvalue);
  if (size > STRPACK_MAXINTSIZE || size <= 0)
    luaL_error(packstate->state, "integral size (%d) out of limits [1,%d]",
               size, STRPACK_MAXINTSIZE);
  return size;
}

/* Classify the next format character and record its size. Options that only
** change the state return STRPACK_NOTHING with size 0.
*/
static StrPackKind strpack_getoption(StrPackState *packstate, const char **format, int *size)
{
  /* Dummy structure used to obtain the native alignment of the widest type. */
  struct AlignmentProbe { char character; union { double number; void *pointer; } widest; };
  lua_State *L = packstate->state;
  int option = *(*format)++;
  *size = 0;
  switch (option) {
  case 'b': *size = (int)sizeof(char); return STRPACK_SINT;
  case 'B': *size = (int)sizeof(char); return STRPACK_UINT;
  case 'h': *size = (int)sizeof(short); return STRPACK_SINT;
  case 'H': *size = (int)sizeof(short); return STRPACK_UINT;
  case 'l': *size = (int)sizeof(long); return STRPACK_SINT;
  case 'L': *size = (int)sizeof(long); return STRPACK_UINT;
  case 'j': *size = STRPACK_INTSIZE; return STRPACK_SINT;
  case 'J': *size = STRPACK_INTSIZE; return STRPACK_UINT;
  case 'T': *size = (int)sizeof(size_t); return STRPACK_UINT;
  case 'f': *size = (int)sizeof(float); return STRPACK_FLOAT;
  case 'n': *size = (int)sizeof(double); return STRPACK_NUMBER;
  case 'd': *size = (int)sizeof(double); return STRPACK_DOUBLE;
  case 'i': *size = strpack_getnumlimit(packstate, format, (int)sizeof(int)); return STRPACK_SINT;
  case 'I': *size = strpack_getnumlimit(packstate, format, (int)sizeof(int)); return STRPACK_UINT;
  case 's': *size = strpack_getnumlimit(packstate, format, (int)sizeof(size_t)); return STRPACK_PREFSTR;
  case 'c':
    *size = strpack_getnum(format, -1);
    if (*size == -1) luaL_error(L, "missing size for format option 'c'");
    return STRPACK_FIXEDSTR;
  case 'z': return STRPACK_ZEROSTR;
  case 'x': *size = 1; return STRPACK_PADDING;
  case 'X': return STRPACK_ALIGNONLY;
  case ' ': return STRPACK_NOTHING;
  case '<': packstate->islittle = 1; return STRPACK_NOTHING;
  case '>': packstate->islittle = 0; return STRPACK_NOTHING;
  case '=': packstate->islittle = strpack_native.first; return STRPACK_NOTHING;
  case '!':
    packstate->maxalign = strpack_getnumlimit(packstate, format,
                                              (int)((size_t)&((struct AlignmentProbe *)0)->widest));
    return STRPACK_NOTHING;
  default:
    luaL_error(L, "invalid format option '%c'", option);
  }
  return STRPACK_NOTHING;  /* not reached */
}

/* Classify the next option and compute both its size and the number of pad
** bytes needed to align it, given how many bytes have been written or read so
** far. Fixed-size strings are never aligned; 'X' takes the alignment from the
** option that follows it and emits nothing itself.
*/
static StrPackKind strpack_getdetails(StrPackState *packstate, size_t totalsize,
                                      const char **format, int *size, int *alignment)
{
  lua_State *L = packstate->state;
  StrPackKind kind = strpack_getoption(packstate, format, size);
  int align = *size;  /* by default the alignment equals the size */
  if (kind == STRPACK_ALIGNONLY) {
    if (**format == '\0' || strpack_getoption(packstate, format, &align) == STRPACK_FIXEDSTR ||
        align == 0)
      luaL_argerror(L, 1, "invalid next option for option 'X'");
  }
  if (align <= 1 || kind == STRPACK_FIXEDSTR) {
    *alignment = 0;
  } else {
    if (align > packstate->maxalign) align = packstate->maxalign;
    if ((align & (align - 1)) != 0)
      luaL_argerror(L, 1, "format asks for alignment not power of 2");
    *alignment = (align - (int)(totalsize & (size_t)(align - 1))) & (align - 1);
  }
  return kind;
}

/* -- string.pack --------------------------------------------------------- */

/* string.pack(format, value...) -> binary string.
**
** Inputs: a format string and one value per non-padding option in it.
** Output: the packed bytes. Effects: none; errors describe the offending
** argument and follow the reference wording.
*/
int lj_str_pack(lua_State *L)
{
  StrPackState packstate;
  luaL_Buffer buffer;
  const char *format = luaL_checkstring(L, 1);
  size_t totalsize = 0;  /* bytes produced so far, used for alignment */
  int argument = 1;      /* index of the value consumed by the current option */
  packstate.state = L;
  packstate.islittle = strpack_native.first;
  packstate.maxalign = 1;
  luaL_buffinit(L, &buffer);
  while (*format != '\0') {
    char chunk[2 * STRPACK_MAXINTSIZE];  /* padding plus one fixed-size item */
    int size, alignment, written = 0;
    StrPackKind kind = strpack_getdetails(&packstate, totalsize, &format, &size, &alignment);
    argument++;
    while (written < alignment) chunk[written++] = STRPACK_PADBYTE;
    switch (kind) {
    case STRPACK_SINT: {
      double value = luaL_checknumber(L, argument);
      uint64_t bits = strpack_checkrange(L, argument, value, size, 1);
      strpack_writebits(chunk + written, bits, packstate.islittle, size, value < 0);
      written += size;
      break;
    }
    case STRPACK_UINT: {
      double value = luaL_checknumber(L, argument);
      uint64_t bits = strpack_checkrange(L, argument, value, size, 0);
      strpack_writebits(chunk + written, bits, packstate.islittle, size, 0);
      written += size;
      break;
    }
    case STRPACK_FLOAT: {
      float value = (float)luaL_checknumber(L, argument);
      strpack_copywithendian(chunk + written, (const char *)&value, size,
                            packstate.islittle);
      written += size;
      break;
    }
    case STRPACK_NUMBER:
    case STRPACK_DOUBLE: {
      double value = luaL_checknumber(L, argument);
      strpack_copywithendian(chunk + written, (const char *)&value, size,
                            packstate.islittle);
      written += size;
      break;
    }
    case STRPACK_FIXEDSTR: {
      size_t length;
      const char *text = luaL_checklstring(L, argument, &length);
      luaL_argcheck(L, length <= (size_t)size, argument, "string longer than given size");
      luaL_addlstring(&buffer, chunk, (size_t)written);  /* leading alignment */
      luaL_addlstring(&buffer, text, length);
      for (; length < (size_t)size; length++) luaL_addchar(&buffer, STRPACK_PADBYTE);
      totalsize += (size_t)alignment + (size_t)size;
      continue;
    }
    case STRPACK_PREFSTR: {
      size_t length;
      const char *text = luaL_checklstring(L, argument, &length);
      /* The bound is computed in 64 bits: shifting a 32-bit size_t by 32 is
      ** undefined, and on arm turned the bound into 1, rejecting every string.
      */
      luaL_argcheck(L, size >= STRPACK_INTSIZE ||
		    (uint64_t)length < ((uint64_t)1 << (size * 8)),
                    argument, "string length does not fit in given size");
      strpack_writebits(chunk + written, (uint64_t)length, packstate.islittle, size, 0);
      written += size;
      luaL_addlstring(&buffer, chunk, (size_t)written);
      luaL_addlstring(&buffer, text, length);
      totalsize += (size_t)alignment + (size_t)size + length;
      continue;
    }
    case STRPACK_ZEROSTR: {
      size_t length;
      const char *text = luaL_checklstring(L, argument, &length);
      luaL_argcheck(L, strlen(text) == length, argument, "string contains zeros");
      luaL_addlstring(&buffer, chunk, (size_t)written);
      luaL_addlstring(&buffer, text, length);
      luaL_addchar(&buffer, '\0');
      totalsize += (size_t)alignment + length + 1;
      continue;
    }
    case STRPACK_PADDING:
      /* 'x' emits one pad byte and consumes no argument, so undo the
      ** increment; this is the fallthrough case of the reference switch. */
      chunk[written++] = STRPACK_PADBYTE;
      argument--;
      break;
    case STRPACK_ALIGNONLY:
    case STRPACK_NOTHING:
      argument--;  /* options that consume no value */
      break;
    }
    luaL_addlstring(&buffer, chunk, (size_t)written);
    totalsize += (size_t)written;
  }
  luaL_pushresult(&buffer);
  return 1;
}

/* -- string.packsize ----------------------------------------------------- */

/* string.packsize(format) -> number of bytes string.pack would produce.
**
** Inputs: a format string. Output: its fixed size. Effects: none. A format
** containing 's' or 'z' has no fixed size and is rejected, as in the
** reference.
*/
int lj_str_packsize(lua_State *L)
{
  StrPackState packstate;
  const char *format = luaL_checkstring(L, 1);
  size_t totalsize = 0;
  packstate.state = L;
  packstate.islittle = strpack_native.first;
  packstate.maxalign = 1;
  while (*format != '\0') {
    int size, alignment;
    StrPackKind kind = strpack_getdetails(&packstate, totalsize, &format, &size, &alignment);
    luaL_argcheck(L, kind != STRPACK_PREFSTR && kind != STRPACK_ZEROSTR, 1,
                  "variable-length format");
    luaL_argcheck(L, totalsize <= STRPACK_MAXSIZE - (size_t)(size + alignment), 1,
                  "format result too large");
    totalsize += (size_t)(size + alignment);
  }
  lua_pushnumber(L, (lua_Number)totalsize);
  return 1;
}

/* -- string.unpack ------------------------------------------------------- */

/* Read one integer of "size" bytes. Sizes below 8 are sign-extended when the
** format is signed; sizes above 8 must have unused bytes equal to the sign
** extension, otherwise the value does not fit in a 64-bit integer and the
** reference raises an error, which is reproduced here.
*/
static double strpack_unpackint(lua_State *L, const char *data, int islittle, int size, int issigned)
{
  uint64_t bits = strpack_readbits(data, islittle, size);
  int i;
  if (size < STRPACK_INTSIZE && issigned) {
    uint64_t mask = (uint64_t)1 << (size * 8 - 1);
    bits = (bits ^ mask) - mask;  /* propagate the sign into the high bits */
  }
  if (size > STRPACK_INTSIZE) {
    int fill = (issigned && (bits >> 63) != 0) ? 0xFF : 0x00;
    for (i = STRPACK_INTSIZE; i < size; i++)
      if ((unsigned char)data[islittle ? i : size - 1 - i] != (unsigned char)fill)
        luaL_error(L, "%d-byte integer does not fit into Lua Integer", size);
  }
  return issigned ? (double)(int64_t)bits : (double)bits;
}

/* Translate the start position the way the reference helper posrelatI does:
** positive values are used as they are, zero and "too negative" both mean the
** first byte, and other negatives count back from the end. The result is
** 1-based; the caller subtracts one and rejects anything past the last byte.
*/
static size_t strpack_posrelat(lua_Integer position, size_t length)
{
  if (position > 0) return (size_t)position;
  if (position == 0) return 1;
  if (position < -(lua_Integer)length) return 1;
  return length + (size_t)position + 1;
}

/* string.unpack(format, data [, position]) -> values..., next position.
**
** Inputs: a format string, the binary string and the optional 1-based start
** position (negative counts from the end).
** Output: one value per non-padding option, followed by the 1-based position
** of the first unread byte. Effects: none; a short buffer raises "data string
** too short" naming argument 2, as the reference does.
*/
int lj_str_unpack(lua_State *L)
{
  StrPackState packstate;
  const char *format = luaL_checkstring(L, 1);
  size_t datalength, position;
  const char *data = luaL_checklstring(L, 2, &datalength);
  int results = 0;
  packstate.state = L;
  packstate.islittle = strpack_native.first;
  packstate.maxalign = 1;
  position = strpack_posrelat(luaL_optinteger(L, 3, 1), datalength) - 1;
  luaL_argcheck(L, position <= datalength, 3, "initial position out of string");
  while (*format != '\0') {
    int size, alignment;
    StrPackKind kind = strpack_getdetails(&packstate, position, &format, &size, &alignment);
    luaL_argcheck(L, (size_t)(alignment + size) <= datalength - position, 2,
                  "data string too short");
    position += (size_t)alignment;
    results++;
    luaL_checkstack(L, 2, "too many results");
    switch (kind) {
    case STRPACK_SINT:
      lua_pushnumber(L, strpack_unpackint(L, data + position, packstate.islittle, size, 1));
      break;
    case STRPACK_UINT:
      lua_pushnumber(L, strpack_unpackint(L, data + position, packstate.islittle, size, 0));
      break;
    case STRPACK_FLOAT: {
      float value;
      strpack_copywithendian((char *)&value, data + position, size,
                            packstate.islittle);
      lua_pushnumber(L, (lua_Number)value);
      break;
    }
    case STRPACK_NUMBER:
    case STRPACK_DOUBLE: {
      double value;
      strpack_copywithendian((char *)&value, data + position, size,
                            packstate.islittle);
      lua_pushnumber(L, (lua_Number)value);
      break;
    }
    case STRPACK_FIXEDSTR:
      lua_pushlstring(L, data + position, (size_t)size);
      break;
    case STRPACK_PREFSTR: {
      size_t length = (size_t)strpack_unpackint(L, data + position, packstate.islittle, size, 0);
      luaL_argcheck(L, length <= datalength - position - (size_t)size, 2,
                    "data string too short");
      lua_pushlstring(L, data + position + size, length);
      position += length;  /* skip the string body */
      break;
    }
    case STRPACK_ZEROSTR: {
      size_t length = strlen(data + position);
      luaL_argcheck(L, position + length < datalength, 2,
                    "unfinished string for format 'z'");
      lua_pushlstring(L, data + position, length);
      position += length + 1;  /* skip the string and its terminator */
      break;
    }
    case STRPACK_PADDING:
    case STRPACK_ALIGNONLY:
    case STRPACK_NOTHING:
      results--;  /* options that produce no value */
      break;
    }
    position += (size_t)size;
  }
  lua_pushnumber(L, (lua_Number)(position + 1));  /* next position, 1-based */
  return results + 1;
}
