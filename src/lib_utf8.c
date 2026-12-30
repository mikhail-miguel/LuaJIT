/*
** UTF-8 library for LuaJIT -- Lua 5.3+ compatibility.
** Copyright (C) 2005-2026 Mike Pall. See Copyright Notice in luajit.h
**
** Ported from Lua 5.4.9 lutf8lib.c:
** Copyright (C) 1994-2024 Lua.org, PUC-Rio. See Copyright Notice in lua.h
**
** The behaviour, including every error message and the exact argument checks,
** follows the reference implementation, so code and test suites written for
** Lua 5.3/5.4 keep working (see docs/compat/04-decisions.md, ADR-007).
**
** Adaptations for LuaJIT:
**   * luaL_register instead of luaL_newlib (5.1 C API entry point);
**   * lua_pushnil instead of the 5.4-only luaL_pushfail;
**   * UTF-8 encoding of a code point is done inline instead of through the
**     5.4-only "%U" format of lua_pushfstring;
**   * the relax/strict distinction of Lua 5.4 ("lax" argument) is kept, since
**     it is additive and Lua 5.3 code simply omits it.
*/

#define lib_utf8_c
#define LUA_LIB

#include <limits.h>

#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

#include "lj_obj.h"
#include "lj_lib.h"

#define MAXUNICODE	0x10FFFFu	/* maximum valid Unicode code point */
#define MAXUTF		0x7FFFFFFFu	/* maximum value the encoding can hold */
#define UTF8BUFFSZ	8		/* maximum bytes of one encoded code point */

#define MSGInvalid	"invalid UTF-8 code"

/* Integer type for decoded UTF-8 values; MAXUTF needs 31 bits. */
typedef unsigned int utfint;

#define iscont(c)	(((c) & 0xC0) == 0x80)
#define iscontp(p)	iscont(*(p))

/* Translate a relative string position: negative means back from end.
** Same helper as in lib_string.c, kept local to avoid exporting it.
*/
static int32_t utf8_posrelat(int32_t pos, size_t len)
{
  if (pos >= 0) return pos;
  else if (0u - (size_t)pos > len) return 0;
  else return (int32_t)len + pos + 1;
}

/*
** Decode one UTF-8 sequence, returning NULL if the byte sequence is invalid.
** The `limits` table stores the minimum value for each sequence length, to
** reject overlong representations. Its first entry forces an error for
** non-ASCII bytes with no continuation bytes (count == 0).
*/
static const char *utf8_decode(const char *s, utfint *val, int strict)
{
  static const utfint limits[] =
    {~(utfint)0, 0x80, 0x800, 0x10000u, 0x200000u, 0x4000000u};
  unsigned int c = (unsigned char)s[0];
  utfint res = 0;  /* final result */
  if (c < 0x80) {  /* ASCII? */
    res = c;
  } else if (c >= 0xfe) {  /* 1111 1110b or more? */
    return NULL;  /* would need six or more continuation bytes */
  } else {
    int count = 0;  /* to count the number of continuation bytes */
    for (; c & 0x40; c <<= 1) {  /* while it needs continuation bytes... */
      unsigned int cc = (unsigned char)s[++count];  /* read next byte */
      if (!iscont(cc))  /* not a continuation byte? */
	return NULL;  /* invalid byte sequence */
      res = (res << 6) | (cc & 0x3F);  /* add lower 6 bits from cont. byte */
    }
    res |= ((utfint)(c & 0x7F) << (count * 5));  /* add first byte */
    if (res > MAXUTF || res < limits[count])
      return NULL;  /* invalid byte sequence */
    s += count;  /* skip the continuation bytes read so far */
  }
  if (strict) {
    /* reject invalid code points: too large or surrogates */
    if (res > MAXUNICODE || (0xD800u <= res && res <= 0xDFFFu))
      return NULL;
  }
  if (val) *val = res;
  return s + 1;  /* +1 to include the first byte */
}

/* Encode Unicode code point `cp` as UTF-8 into `buf`, return byte count. */
static int utf8_encode(char *buf, utfint cp)
{
  int n;
  if (cp < 0x80) {
    buf[0] = (char)cp;
    return 1;
  } else if (cp < 0x800) {
    buf[0] = (char)(0xC0 | (cp >> 6));
    n = 1;
  } else if (cp < 0x10000) {
    buf[0] = (char)(0xE0 | (cp >> 12));
    n = 2;
  } else if (cp < 0x200000) {
    buf[0] = (char)(0xF0 | (cp >> 18));
    n = 3;
  } else if (cp < 0x4000000) {
    buf[0] = (char)(0xF8 | (cp >> 24));
    n = 4;
  } else {
    buf[0] = (char)(0xFC | (cp >> 30));
    n = 5;
  }
  {
    int i;
    for (i = n; i >= 1; i--) {  /* continuation bytes, last to first */
      buf[i] = (char)(0x80 | (cp & 0x3F));
      cp >>= 6;
    }
  }
  return n + 1;  /* first byte plus continuations */
}

/* -- Library functions --------------------------------------------------- */

#define LJLIB_MODULE_utf8

/*
** utf8.len(s [, i [, j [, lax]]]) --> number of characters that start in
** the range [i,j], or nil plus the current position if `s` is not well
** formed in that interval.
*/
LJLIB_CF(utf8_len)
{
  int32_t n = 0;  /* counter for the number of characters */
  size_t len;  /* string length in bytes */
  const char *s = luaL_checklstring(L, 1, &len);
  int32_t posi = utf8_posrelat((int32_t)luaL_optinteger(L, 2, 1), len);
  int32_t posj = utf8_posrelat((int32_t)luaL_optinteger(L, 3, -1), len);
  int lax = lua_toboolean(L, 4);
  luaL_argcheck(L, 1 <= posi && --posi <= (int32_t)len, 2,
		"initial position out of bounds");
  luaL_argcheck(L, --posj < (int32_t)len, 3, "final position out of bounds");
  while (posi <= posj) {
    const char *s1 = utf8_decode(s + posi, NULL, !lax);
    if (s1 == NULL) {  /* conversion error? */
      lua_pushnil(L);  /* return fail ... */
      lua_pushinteger(L, posi + 1);  /* ... and current position */
      return 2;
    }
    posi = (int32_t)(s1 - s);
    n++;
  }
  lua_pushinteger(L, n);
  return 1;
}

/*
** utf8.codepoint(s [, i [, j [, lax]]]) -> code points of all characters that
** start in the range [i,j].
*/
LJLIB_CF(utf8_codepoint)
{
  size_t len;
  const char *s = luaL_checklstring(L, 1, &len);
  int32_t posi = utf8_posrelat((int32_t)luaL_optinteger(L, 2, 1), len);
  int32_t pose = utf8_posrelat((int32_t)luaL_optinteger(L, 3, posi), len);
  int lax = lua_toboolean(L, 4);
  int n;
  const char *se;
  luaL_argcheck(L, posi >= 1, 2, "out of bounds");
  luaL_argcheck(L, pose <= (int32_t)len, 3, "out of bounds");
  if (posi > pose) return 0;  /* empty interval; return no values */
  if (pose - posi >= (int32_t)INT_MAX)  /* (int32_t -> int) overflow? */
    return luaL_error(L, "string slice too long");
  n = (int)(pose - posi) + 1;  /* upper bound for number of returns */
  luaL_checkstack(L, n, "string slice too long");
  n = 0;  /* count the number of returns */
  se = s + pose;  /* string end */
  for (s += posi - 1; s < se;) {
    utfint code;
    s = utf8_decode(s, &code, !lax);
    if (s == NULL)
      return luaL_error(L, MSGInvalid);
    lua_pushinteger(L, code);
    n++;
  }
  return n;
}

/* Check argument `arg` and encode it into the buffer. Returns byte count. */
static int utf8_checkchar(lua_State *L, int arg, char *buf)
{
  /* The range is checked on the number itself: lua_Integer is as wide as a
  ** pointer here, so on arm and ppc narrowing 0x80000000 first would turn it
  ** into a value the check accepts.
  */
  lua_Number value = luaL_checknumber(L, arg);
  luaL_argcheck(L, value >= 0 && value <= (lua_Number)MAXUTF, arg,
		"value out of range");
  return utf8_encode(buf, (utfint)value);
}

/*
** utf8.char(n1, n2, ...) -> char(n1)..char(n2)...
*/
LJLIB_CF(utf8_char)
{
  int n = lua_gettop(L);  /* number of arguments */
  if (n == 1) {  /* common case: a single character */
    char buf[UTF8BUFFSZ];
    int len = utf8_checkchar(L, 1, buf);
    lua_pushlstring(L, buf, (size_t)len);
  } else {
    int i;
    luaL_Buffer b;
    luaL_buffinit(L, &b);
    for (i = 1; i <= n; i++) {
      char buf[UTF8BUFFSZ];
      int len = utf8_checkchar(L, i, buf);
      lua_pushlstring(L, buf, (size_t)len);
      luaL_addvalue(&b);  /* one push per character: the buffer may move */
    }
    luaL_pushresult(&b);
  }
  return 1;
}

/*
** utf8.offset(s, n [, i]) -> index where the n-th character counting from
** position `i` starts; 0 means the character at `i`.
*/
LJLIB_CF(utf8_offset)
{
  size_t len;
  const char *s = luaL_checklstring(L, 1, &len);
  int32_t n = (int32_t)luaL_checkinteger(L, 2);
  int32_t posi = (n >= 0) ? 1 : (int32_t)len + 1;
  posi = utf8_posrelat((int32_t)luaL_optinteger(L, 3, posi), len);
  luaL_argcheck(L, 1 <= posi && --posi <= (int32_t)len, 3,
		"position out of bounds");
  if (n == 0) {
    /* find the beginning of the current byte sequence */
    while (posi > 0 && iscontp(s + posi)) posi--;
  } else {
    if (iscontp(s + posi))
      return luaL_error(L, "initial position is a continuation byte");
    if (n < 0) {
      while (n < 0 && posi > 0) {  /* move back */
	do {  /* find the beginning of the previous character */
	  posi--;
	} while (posi > 0 && iscontp(s + posi));
	n++;
      }
    } else {
      n--;  /* do not move for the 1st character */
      while (n > 0 && posi < (int32_t)len) {
	do {  /* find the beginning of the next character */
	  posi++;
	} while (iscontp(s + posi));  /* (cannot pass the final '\0') */
	n--;
      }
    }
  }
  if (n == 0)  /* did it find the given character? */
    lua_pushinteger(L, posi + 1);
  else  /* no such character */
    lua_pushnil(L);
  return 1;
}

/* Iterator for utf8.codes(). `strict` selects the 5.4 validation mode. */
static int utf8_iter(lua_State *L, int strict)
{
  size_t len;
  const char *s = luaL_checklstring(L, 1, &len);
  uint32_t n = (uint32_t)lua_tointeger(L, 2);
  if (n < len) {
    while (iscontp(s + n)) n++;  /* go to the next character */
  }
  if (n >= len)  /* (also handles the original 'n' being negative) */
    return 0;  /* no more code points */
  else {
    utfint code;
    const char *next = utf8_decode(s + n, &code, strict);
    if (next == NULL || iscontp(next))
      return luaL_error(L, MSGInvalid);
    lua_pushinteger(L, (int32_t)(n + 1));
    lua_pushinteger(L, (int32_t)code);
    return 2;
  }
}

static int utf8_iterstrict(lua_State *L)
{
  return utf8_iter(L, 1);
}

static int utf8_iterlax(lua_State *L)
{
  return utf8_iter(L, 0);
}

/*
** utf8.codes(s [, lax]) -> iterator over (position, code point) pairs.
*/
LJLIB_CF(utf8_codes)
{
  int lax = lua_toboolean(L, 2);
  const char *s = luaL_checkstring(L, 1);
  luaL_argcheck(L, !iscontp(s), 1, MSGInvalid);
  lua_pushcfunction(L, lax ? utf8_iterlax : utf8_iterstrict);
  lua_pushvalue(L, 1);
  lua_pushinteger(L, 0);
  return 3;
}

/*
** Pattern matching a single UTF-8 character.
**
** The reference implementation uses "[\0-\x7F\xC2-\xFD][\x80-\xBF]*".
** LuaJIT's pattern engine is the 5.1 one, which scans patterns as C strings,
** so a literal NUL inside a set is not representable and the set starts at
** 0x01 instead. Consequence, documented in 05-pending.md: charpattern does not
** match a NUL byte, although NUL is a valid one-byte UTF-8 sequence. The
** functions in this library (len, codepoint, codes) are length aware and
** handle NUL correctly, so this only affects gmatch/gsub users that feed
** binary data containing NUL bytes.
*/
#define UTF8PATT	"[\x01-\x7F\xC2-\xFD][\x80-\xBF]*"

#include "lj_libdef.h"

LUALIB_API int luaopen_utf8(lua_State *L)
{
  LJ_LIB_REG(L, LUA_UTFLIBNAME, utf8);
  lua_pushlstring(L, UTF8PATT, sizeof(UTF8PATT)/sizeof(char) - 1);
  lua_setfield(L, -2, "charpattern");
  return 1;
}
