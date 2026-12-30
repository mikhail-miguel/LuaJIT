/* DEBT-080: close each state, including after the parser unwinds. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "lua.h"
#include "lauxlib.h"
#include "lj_arch.h"

typedef struct {
  const char *source;
  const char *error;
} Case;

static const Case cases[] = {
  {"global x; return missing", "variable 'missing' not declared"},
  {"global x,", "unexpected symbol near '<eof>'"},
  {"global x, y<bad>", "unknown attribute 'bad'"},
  {"global x, y<close>", "global variables cannot be to-be-closed"},
  {"global x =", "unexpected symbol near '<eof>'"},
  {"global a, a", "global 'a' already defined"},
  {"global x; global x", "global 'x' already defined"},
  {"global x<const> = 1; x=2", "attempt to assign to const variable 'x'"},
  {"global x; return 'foo", "unfinished string near '<eof>'"},
  {"global a; global b = b", "variable 'b' not declared"},
  {"global x; local function f() global y; return missing end",
   "variable 'missing' not declared"},
  {"global x, y = function() global a,b,c,d,e,f,g,h,i; return missing end, 1",
   "variable 'missing' not declared"},
  {"global a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,", "unexpected symbol near '<eof>'"},
  {"global x = 42; return x", NULL},
  {"global *; return 42", NULL},
  {"global a, b = 42, a; return b or a", NULL},
  {"global x, y = function() global a,b,c,d,e,f,g,h,i; return 40 end, 2; "
   "global a; return x()+y", NULL},
  {"global x<const> = 42; return (function() return x end)()", NULL}
};

#if !LJ_64 || LJ_GC64
/* Expose individual allocations to LSan and check balance in normal builds. */
static void *count_alloc(void *ud, void *ptr, size_t old, size_t size)
{
  size_t *live = (size_t *)ud;
  void *p;
  if (!size) {
    free(ptr);
    *live -= old;
    return NULL;
  }
  p = realloc(ptr, size);
  if (p) *live = *live - old + size;
  return p;
}
#endif

static int probe(const Case *c, const char *mode)
{
  size_t live = 0;
#if LJ_64 && !LJ_GC64
  lua_State *L = luaL_newstate();  /* Requires the low-address allocator. */
#else
  lua_State *L = lua_newstate(count_alloc, &live);
#endif
  int status, ok;
  if (!L) return 0;
  status = luaL_loadbufferx(L, c->source, strlen(c->source), "=gdecl", mode);
  if (c->error) {
    const char *msg = lua_tostring(L, -1);
    ok = status == LUA_ERRSYNTAX && msg && !strncmp(msg, "gdecl:1: ", 9) &&
         !strcmp(msg+9, c->error);
  } else {
    ok = !status && lua_pcall(L, 0, 1, 0) == 0 && lua_tointeger(L, -1) == 42;
  }
  lua_close(L);
  if (!ok || live)
    fprintf(stderr, "%s: %s (status %d, live %lu)\n",
            mode, c->source, status, (unsigned long)live);
  return ok && !live;
}

int main(void)
{
  unsigned i, failed = 0;
  for (i = 0; i < sizeof(cases)/sizeof(cases[0]); i++) {
    failed += !probe(&cases[i], "t");
    failed += !probe(&cases[i], "tE");
  }
  printf("gdecl_close: %u states, %u failed\n", 2*i, failed);
  return failed != 0;
}
