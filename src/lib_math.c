/*
** Math library.
** Copyright (C) 2005-2026 Mike Pall. See Copyright Notice in luajit.h
*/

#include <math.h>

#define lib_math_c
#define LUA_LIB

#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

#include "lj_obj.h"
#include "lj_err.h"
#include "lj_str.h"
#include "lj_strscan.h"
#include "lj_lib.h"
#include "lj_vm.h"
#include "lj_prng.h"

/* ------------------------------------------------------------------------ */

#define LJLIB_MODULE_math

LJLIB_ASM(math_abs)		LJLIB_REC(.)
{
  lj_lib_checknumber(L, 1);
  return FFH_RETRY;
}
LJLIB_ASM_(math_floor)		LJLIB_REC(math_round IRFPM_FLOOR)
LJLIB_ASM_(math_ceil)		LJLIB_REC(math_round IRFPM_CEIL)

LJLIB_ASM(math_sqrt)		LJLIB_REC(math_unary IRFPM_SQRT)
{
  lj_lib_checknum(L, 1);
  return FFH_RETRY;
}
LJLIB_ASM_(math_log10)		LJLIB_REC(math_call IRCALL_log10)
LJLIB_ASM_(math_exp)		LJLIB_REC(math_call IRCALL_exp)
LJLIB_ASM_(math_sin)		LJLIB_REC(math_call IRCALL_sin)
LJLIB_ASM_(math_cos)		LJLIB_REC(math_call IRCALL_cos)
LJLIB_ASM_(math_tan)		LJLIB_REC(math_call IRCALL_tan)
LJLIB_ASM_(math_asin)		LJLIB_REC(math_call IRCALL_asin)
LJLIB_ASM_(math_acos)		LJLIB_REC(math_call IRCALL_acos)
LJLIB_ASM_(math_atan)		LJLIB_REC(math_call IRCALL_atan)
LJLIB_ASM_(math_sinh)		LJLIB_REC(math_call IRCALL_sinh)
LJLIB_ASM_(math_cosh)		LJLIB_REC(math_call IRCALL_cosh)
LJLIB_ASM_(math_tanh)		LJLIB_REC(math_call IRCALL_tanh)
LJLIB_ASM_(math_frexp)
LJLIB_ASM_(math_modf)

LJLIB_ASM(math_log)		LJLIB_REC(math_log)
{
  double x = lj_lib_checknum(L, 1);
  if (L->base+1 < L->top) {
    double y = lj_lib_checknum(L, 2);
#ifdef LUAJIT_NO_LOG2
    x = log(x); y = 1.0 / log(y);
#else
    x = lj_vm_log2(x); y = 1.0 / lj_vm_log2(y);
#endif
    setnumV(L->base-1-LJ_FR2, x*y);  /* Do NOT join the expression to x / y. */
    return FFH_RES(1);
  }
  return FFH_RETRY;
}

LJLIB_LUA(math_deg) /* function(x) return x * 57.29577951308232 end */
LJLIB_LUA(math_rad) /* function(x) return x * 0.017453292519943295 end */

LJLIB_ASM(math_atan2)		LJLIB_REC(.)
{
  lj_lib_checknum(L, 1);
  lj_lib_checknum(L, 2);
  return FFH_RETRY;
}
LJLIB_ASM_(math_pow)		LJLIB_REC(.)
LJLIB_ASM_(math_fmod)

/* math.mod(x, y) -- the Lua 5.1 name of math.fmod.
**
** History: 5.1 shipped math.mod behind LUA_COMPAT_MOD, deprecated but on by
** default; 5.2 removed the name. Removing a name breaks old programs that
** call it, and there is no conflict in keeping both, so it stays (ADR-012).
** It is a separate function value, exactly as in 5.1, and computes the same
** truncated remainder as math.fmod: fmod(7, 3) = 1, fmod(-7, 3) = -1.
**
** Inputs: two numbers (either may be a numeric string, like every other math
** function). Output: the C fmod of the two. Effect: none beyond the result.
*/
LJLIB_CF(math_mod)
{
  double x = lj_lib_checknum(L, 1), y = lj_lib_checknum(L, 2);
  lua_pushnumber(L, fmod(x, y));
  return 1;
}

LJLIB_ASM(math_ldexp)		LJLIB_REC(.)
{
  lj_lib_checknum(L, 1);
#if LJ_DUALNUM && !LJ_TARGET_X86ORX64
  lj_lib_checkint(L, 2);
#else
  lj_lib_checknum(L, 2);
#endif
  return FFH_RETRY;
}

LJLIB_ASM(math_min)		LJLIB_REC(math_minmax IR_MIN)
{
  int i = 0;
  do { lj_lib_checknumber(L, ++i); } while (L->base+i < L->top);
  return FFH_RETRY;
}
LJLIB_ASM_(math_max)		LJLIB_REC(math_minmax IR_MAX)

LJLIB_PUSH(3.14159265358979323846) LJLIB_SET(pi)
LJLIB_PUSH(1e310) LJLIB_SET(huge)

/* ------------------------------------------------------------------------ */

/* This implements a Tausworthe PRNG with period 2^223. Based on:
**   Tables of maximally-equidistributed combined LFSR generators,
**   Pierre L'Ecuyer, 1991, table 3, 1st entry.
** Full-period ME-CF generator with L=64, J=4, k=223, N1=49.
*/

/* Union needed for bit-pattern conversion between uint64_t and double. */
typedef union { uint64_t u64; double d; } U64double;

/* PRNG seeding function. */
static void random_seed(PRNGState *rs, double d)
{
  uint32_t r = 0x11090601;  /* 64-k[i] as four 8 bit constants. */
  int i;
  for (i = 0; i < 4; i++) {
    U64double u;
    uint32_t m = 1u << (r&255);
    r >>= 8;
    u.d = d = d * 3.14159265358979323846 + 2.7182818284590452354;
    if (u.u64 < m) u.u64 += m;  /* Ensure k[i] MSB of u[i] are non-zero. */
    rs->u[i] = u.u64;
  }
  for (i = 0; i < 10; i++)
    (void)lj_prng_u64(rs);
}

/* PRNG extract function. */
LJLIB_PUSH(top-2)  /* Upvalue holds userdata with PRNGState. */
/* Validate one argument of the integer forms of math.random.
**
** Lua 5.3 requires whole numbers here and rejects anything else instead of
** silently rounding; the message is the reference one so that programs and
** test suites written for 5.3 keep their expectations. LuaJIT stores every
** number as a double, so "whole number" means an exact integral value in the
** int64 range (ADR-002), not a separate integer subtype.
*/
static void math_randomcheckintegral(lua_State *L, int argument, double value)
{
  if (value != lj_vm_floor(value) ||
      value <= -9223372036854775808.0 || value >= 9223372036854775808.0)
    lj_err_arg(L, argument, LJ_ERR_NOINT);
}

/* math.random([m [, n]]) -- float in [0,1), integer in [1,m], integer in [m,n]
** or, with m == 0 and a single argument, an integer with all bits random.
**
** Inputs: optional whole numbers (a fractional argument is an error, as in
** 5.3). Output: one number. Effects: advances the PRNG state of this state.
** An empty interval (m < 1, or m > n) raises "interval is empty", which LuaJIT
** used to answer with a bogus value; the reference behaviour is reproduced
** here (see docs/compat/03-state.md, stage 3b).
*/
LJLIB_CF(math_random)		LJLIB_REC(.)
{
  int n = (int)(L->top - L->base);
  PRNGState *rs = (PRNGState *)(uddata(udataV(lj_lib_upvalue(L, 1))));
  U64double u;
  double d;
  u.u64 = lj_prng_u64d(rs);
  d = u.d - 1.0;
  if (n > 0) {
#if LJ_DUALNUM
    int isint = 1;
    double r1;
    lj_lib_checknumber(L, 1);
    if (tvisint(L->base)) {
      r1 = (lua_Number)intV(L->base);
    } else {
      isint = 0;
      r1 = numV(L->base);
    }
#else
    double r1 = lj_lib_checknum(L, 1);
#endif
    math_randomcheckintegral(L, 1, r1);
    if (n == 1) {
      if (r1 == 0) {
	/* math.random(0): an integer with all bits random (5.3; kept in 5.4 as
	** deprecated). Only the 53 significant bits of a double can survive,
	** which is recorded as PARTIAL in the inventory.
	*/
	setnumV(L->top++, (lua_Number)(int64_t)lj_prng_u64(rs));
	return 1;
      }
      if (r1 < 1) lj_err_arg(L, 1, LJ_ERR_INTVL);
      d = lj_vm_floor(d*r1) + 1.0;  /* d is an int in range [1, r1] */
    } else {
#if LJ_DUALNUM
      double r2;
      lj_lib_checknumber(L, 2);
      if (tvisint(L->base+1)) {
	r2 = (lua_Number)intV(L->base+1);
      } else {
	isint = 0;
	r2 = numV(L->base+1);
      }
#else
      double r2 = lj_lib_checknum(L, 2);
#endif
      math_randomcheckintegral(L, 2, r2);
      if (r1 > r2) lj_err_arg(L, 1, LJ_ERR_INTVL);
      d = lj_vm_floor(d*(r2-r1+1.0)) + r1;  /* d is an int in range [r1, r2] */
    }
#if LJ_DUALNUM
    /* Keep the integer TValue on dual-number builds, but only while the
    ** result still fits: lj_num2int truncates, and a range above 2^31 would
    ** silently wrap without this guard.
    */
    if (isint && d >= -2147483648.0 && d <= 2147483647.0) {
      setintV(L->top-1, lj_num2int(d));
      return 1;
    }
#endif
  }  /* else: d is a double in range [0, 1] */
  setnumV(L->top++, d);
  return 1;
}

/* PRNG seed function. */
LJLIB_PUSH(top-2)  /* Upvalue holds userdata with PRNGState. */
LJLIB_CF(math_randomseed)
{
  PRNGState *rs = (PRNGState *)(uddata(udataV(lj_lib_upvalue(L, 1))));
  if (L->base != L->top) {
    double seed = lj_lib_checknum(L, 1);
    if (L->base + 2 <= L->top) {
      /* Lua 5.4 accepts a second seed component. Both are folded into the
      ** single 64-bit seed this generator takes, so the sequence is ours
      ** either way; what matters is that accepting two numbers does not
      ** raise, and that the same pair always reproduces the same sequence.
      */
      seed += lj_lib_checknum(L, 2) * 4294967296.0;
    }
    random_seed(rs, seed);
  } else if (!lj_prng_seed_secure(rs)) {
    lj_err_caller(L, LJ_ERR_PRNGSD);
  }
  return 0;
}

/* ------------------------------------------------------------------------ */

/* Largest double below 2^63, i.e. the magnitude limit shared by math.type,
** math.tointeger and math.ult. Values are stored as doubles (ADR-002), so
** "integer" here means "whole number that a 64-bit integer could hold".
*/
#define MATH_INT_LIMIT 9223372036854775808.0  /* 2^63 */

/* Value of a numeric TValue. Inputs: the TValue and the slot to write to.
** Output: *out receives the value; the function returns 1 when the TValue
** holds a number and 0 otherwise. The x86 build keeps a single double
** representation, the arm64 and ppc builds keep 32-bit integers apart
** (LJ_DUALNUM), so both subtypes have to be read here.
*/
static int math_number_value(cTValue *o, lua_Number *out)
{
  if (tvisint(o)) {
    *out = (lua_Number)intV(o);
    return 1;
  }
  if (tvisnum(o)) {
    *out = numV(o);
    return 1;
  }
  return 0;
}

/* Convert an argument to a whole number, the way Lua 5.3 does for its integer
** subtype. Inputs: L and the stack slot number. Outputs: *out receives the
** value; the function returns 1 on success and 0 when the argument is not a
** number, is fractional, or does not fit in 64 bits. Numeric strings are
** accepted, like every other arithmetic operand.
*/
static int math_tointeger_value(lua_State *L, int n, lua_Number *out)
{
  cTValue *o = lj_lib_checkany(L, n);
  TValue converted;
  lua_Number value;
  if (!math_number_value(o, &value)) {
    /* lj_strscan_num returns non-zero on success, like lj_strscan_numberobj. */
    if (!tvisstr(o) || !lj_strscan_num(strV(o), &converted)) return 0;
    value = numV(&converted);
  }
  /* floor(value) == value rejects fractions, NaN and infinities at once. */
  if (!(lj_vm_floor(value) == value) ||
      value < -MATH_INT_LIMIT || value >= MATH_INT_LIMIT)
    return 0;
  *out = value;
  return 1;
}

/* Push one of the two type names, used by math.type. */
static void math_pushtypename(lua_State *L, const char *name)
{
  setstrV(L, L->top++, lj_str_newz(L, name));
}

/* math.type(x) -> "integer" | "float" | nil (Lua 5.3).
**
** Deviation, declared in docs/compat/05-pending.md: there is no integer
** subtype here, so the split is by value — whole numbers inside the 64-bit
** range report "integer" and everything else "float". That is the answer Lua
** 5.3 code tests for; the one thing it cannot reproduce is 3.0 versus 3,
** which are the same value in this runtime.
*/
LJLIB_CF(math_type)
{
  cTValue *o = lj_lib_checkany(L, 1);
  lua_Number ignored;
  /* Only numbers have a type: unlike math.tointeger, this function does not
  ** convert strings, and the reference returns nil for them.
  */
  if (!tvisnumber(o)) {
    setnilV(L->top++);
    return 1;
  }
  math_pushtypename(L, math_tointeger_value(L, 1, &ignored) ?
		       "integer" : "float");
  return 1;
}

/* math.tointeger(x) -> integer, or nil when x has no integer representation.
** Accepts numbers and numeric strings; fractional, infinite and NaN values
** return nil instead of raising, exactly as in Lua 5.3.
*/
LJLIB_CF(math_tointeger)
{
  lua_Number value;
  TValue *o = L->base;
  if (math_tointeger_value(L, 1, &value))
    setnumV(o, value);
  else
    setnilV(o);
  L->top = o + 1;
  return 1;
}

/* math.ult(a, b) -> boolean: compare two values as unsigned 64-bit integers,
** which is how Lua 5.3 orders the negatives above the positives. Operands
** without an integer representation raise the reference error message.
*/
LJLIB_CF(math_ult)
{
  lua_Number a, b;
  if (!math_tointeger_value(L, 1, &a)) lj_err_arg(L, 1, LJ_ERR_NOINT);
  if (!math_tointeger_value(L, 2, &b)) lj_err_arg(L, 2, LJ_ERR_NOINT);
  setboolV(L->top++, (uint64_t)lj_num2i64(a) < (uint64_t)lj_num2i64(b));
  return 1;
}

#include "lj_libdef.h"

LUALIB_API int luaopen_math(lua_State *L)
{
  PRNGState *rs = (PRNGState *)lua_newuserdata(L, sizeof(PRNGState));
  lj_prng_seed_fixed(rs);
  LJ_LIB_REG(L, LUA_MATHLIBNAME, math);
  return 1;
}

