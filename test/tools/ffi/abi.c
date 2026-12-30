/* FFI calling-convention probe: the part of the ABI that needs a C compiler.
 *
 * The suite case (test/cases/regression/19_ffi_call_abi.lua) covers the
 * scalar half of the convention, but it cannot cover structs by value: LuaJIT
 * refuses to cast a Lua function to a C function pointer whose prototype
 * carries a struct or union by value, so a struct argument has to be seen from
 * the C side. This file is that side, and it is also the oracle: every
 * function here returns a value computed two ways -- once from the arguments
 * as the ABI delivered them, and once from the constants that were supposed to
 * be delivered -- so the Lua side compares two numbers produced by C, not a
 * number produced by Lua.
 *
 * Built and run by test/tools/ffi/run.sh (`make ffiabi`), which hands the
 * compiler and the interpreter to this probe: under emulation the interpreter
 * prefix comes from LUAJIT_TEST_INTERPRETER, exactly like the suite.
 *
 * Origin: written for this repository (MIT, same as the base). No code from
 * the RISC-V port is reproduced here; the port is exercised by it.
 */

#include <stdarg.h>
#include <stdint.h>
#include <string.h>

typedef struct { int a, b; } abi_small;
typedef struct { int v[8]; } abi_big;
typedef struct { double x, y; } abi_pair;
typedef struct { int64_t a; int32_t b; int8_t c; } abi_mixed_struct;

/* -- integer arguments past the register file ---------------------------- */

static long w10(long a, long b, long c, long d, long e,
                long f, long g, long h, long i, long j)
{
  return a + 2*b + 3*c + 4*d + 5*e + 6*f + 7*g + 8*h + 9*i + 10*j;
}

long abi_sum10(long a, long b, long c, long d, long e,
               long f, long g, long h, long i, long j)
{
  return w10(a, b, c, d, e, f, g, h, i, j);
}

long abi_sum10_expected(void)
{
  long a = 1, b = 2, c = 3, d = 4, e = 5, f = 6, g = 7, h = 8, i = 9, j = 10;
  return w10(a, b, c, d, e, f, g, h, i, j);
}

long abi_sum10_signed(long a, long b, long c, long d, long e,
                      long f, long g, long h, long i, long j)
{
  return w10(a, b, c, d, e, f, g, h, i, j);
}

long abi_sum10_signed_expected(void)
{
  return w10(-1, -2, -3, -4, -5, -6, -7, -8, -9, -10);
}

/* -- integers and doubles interleaved ------------------------------------ */

static double wmix(int a, double b, int c, double d, int e, double f,
                   int g, double h, int i, double j, double k, double l)
{
  return a + b + 10*c + d + 100*e + f + 1000*g + h + 10000*i + j
    + 1e5*k + 1e6*l;
}

double abi_mixed(int a, double b, int c, double d, int e, double f,
                 int g, double h, int i, double j, double k, double l)
{
  return wmix(a, b, c, d, e, f, g, h, i, j, k, l);
}

double abi_mixed_expected(void)
{
  return wmix(1, 0.5, 2, 0.25, 3, 0.125, 4, 0.0625, 5, 0.03125, 6, 7);
}

/* -- narrow integers, both signs ----------------------------------------- */

int64_t abi_narrow(int8_t a, int16_t b, int32_t c, int64_t d)
{
  return (int64_t)a + (int64_t)b + (int64_t)c + d;
}

int64_t abi_narrow_expected(void)
{
  int8_t a = -1; int16_t b = -300; int32_t c = -70000; int64_t d = -9000000;
  return (int64_t)a + (int64_t)b + (int64_t)c + d;
}

uint64_t abi_narrow_unsigned(uint8_t a, uint16_t b, uint32_t c)
{
  return (uint64_t)a + (uint64_t)b + (uint64_t)c;
}

uint64_t abi_narrow_unsigned_expected(void)
{
  uint8_t a = 255; uint16_t b = 65535; uint32_t c = 4294967295u;
  return (uint64_t)a + (uint64_t)b + (uint64_t)c;
}

/* -- structs by value, small (in registers) and big (by reference) ------- */

int abi_small_by_value(abi_small s)
{
  return s.a * 1000 + s.b;
}

int abi_small_by_value_expected(void)
{
  abi_small s; s.a = 1; s.b = 2;
  return s.a * 1000 + s.b;
}

int abi_big_by_value(abi_big s)
{
  int k, sum = 0;
  for (k = 0; k < 8; k++) sum += (k + 1) * s.v[k];
  return sum;
}

int abi_big_by_value_expected(void)
{
  abi_big s;
  int k;
  for (k = 0; k < 8; k++) s.v[k] = k + 1;
  return abi_big_by_value(s);
}

int64_t abi_mixed_struct_by_value(abi_mixed_struct s)
{
  return s.a + (int64_t)s.b * 1000 + (int64_t)s.c * 1000000;
}

int64_t abi_mixed_struct_by_value_expected(void)
{
  abi_mixed_struct s; s.a = 7; s.b = 8; s.c = 9;
  return s.a + (int64_t)s.b * 1000 + (int64_t)s.c * 1000000;
}

/* -- structs returned by value ------------------------------------------- */

abi_small abi_small_return(int a, int b)
{
  abi_small s; s.a = a; s.b = b; return s;
}

int abi_small_return_expected(void)
{
  abi_small s = abi_small_return(11, 22);
  return s.a * 1000 + s.b;
}

abi_pair abi_pair_return(double x, double y)
{
  abi_pair p; p.x = x; p.y = y; return p;
}

double abi_pair_return_expected(void)
{
  abi_pair p = abi_pair_return(1.5, -2.25);
  return p.x * 1000 + p.y;
}

abi_big abi_big_return(int base)
{
  abi_big s;
  int k;
  for (k = 0; k < 8; k++) s.v[k] = base + k;
  return s;
}

int abi_big_return_expected(void)
{
  abi_big s = abi_big_return(10);
  int k, sum = 0;
  for (k = 0; k < 8; k++) sum += s.v[k];
  return sum;
}

/* -- variadic calls ------------------------------------------------------ */

long abi_va_sumints(int n, ...)
{
  va_list ap;
  long sum = 0;
  int k;
  va_start(ap, n);
  for (k = 0; k < n; k++) sum += va_arg(ap, int);
  va_end(ap);
  return sum;
}

long abi_va_sumints_expected(void)
{
  return 1 + 2 + 3 + 4 + 5 + 6 + 7 + 8 + 9 + 10;
}

double abi_va_sumdoubles(int n, ...)
{
  va_list ap;
  double sum = 0;
  int k;
  va_start(ap, n);
  for (k = 0; k < n; k++) sum += va_arg(ap, double);
  va_end(ap);
  return sum;
}

double abi_va_sumdoubles_expected(void)
{
  return 1.5 + 2.5 + 3.5 + 4.5 + 5.5 + 6.5 + 7.5 + 8.5;
}

/* Mixed varargs: the caller passes n pairs, each an int followed by a double,
 * which is the interleaving that a separate register file has to get right. */
double abi_va_mixed(int n, ...)
{
  va_list ap;
  double sum = 0;
  int k;
  va_start(ap, n);
  for (k = 0; k < n; k++) {
    int i = va_arg(ap, int);
    double d = va_arg(ap, double);
    sum += (k + 1) * (i + d);
  }
  va_end(ap);
  return sum;
}

double abi_va_mixed_expected(void)
{
  double sum = 0;
  int k;
  /* The caller passes the pair (k+1, (k+1)+0.5) as the k-th pair. */
  for (k = 0; k < 6; k++) sum += (k + 1) * ((k + 1) + ((k + 1) + 0.5));
  return sum;
}

/* -- the callback direction: C calls back into Lua ----------------------- */

long abi_call_cb10(long (*fn)(long, long, long, long, long,
                              long, long, long, long, long))
{
  return fn(1, 2, 3, 4, 5, 6, 7, 8, 9, 10);
}

long abi_call_cb10_expected(void)
{
  return w10(1, 2, 3, 4, 5, 6, 7, 8, 9, 10);
}

double abi_call_cbmix(double (*fn)(int, double, int, double, int, double,
                                   int, double, int, double, double, double))
{
  return fn(1, 0.5, 2, 0.25, 3, 0.125, 4, 0.0625, 5, 0.03125, 6, 7);
}

double abi_call_cbmix_expected(void)
{
  return wmix(1, 0.5, 2, 0.25, 3, 0.125, 4, 0.0625, 5, 0.03125, 6, 7);
}
