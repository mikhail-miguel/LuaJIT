/* Probe: the observable contract of lua_resetthread(), against the reference.
**
** The function is a C API, so the differential cannot be a Lua file like the
** others here: it is a program compiled twice, once against the reference Lua
** 5.4 and once against this fork, and the two outputs must be identical.
** It prints one line per case -- status returned, stack shape after the reset,
** whether the pending __close ran, and with which error object.
**
**   # reference
**   git clone --depth 1 --branch v5.4.9 https://github.com/lua/lua /tmp/lua549
**   make -C /tmp/lua549 all MYCFLAGS="-DLUA_USE_LINUX" MYLIBS="-Wl,-E -ldl"
**   gcc -O1 -I/tmp/lua549 -o rt_ref test/tools/refprobe/resetthread.c \
**       /tmp/lua549/liblua.a -lm -ldl && ./rt_ref
**
**   # this fork
**   gcc -O1 -DLUAJIT_VERSION -I src -o rt_fork \
**       test/tools/refprobe/resetthread.c src/libluajit.a -lm -ldl && ./rt_fork
**
**   diff <(./rt_ref) <(./rt_fork)   # one line differs, case6 is fork-only, case7 checks reuse
**
** Two lines of the reference have no counterpart here and are compiled out:
** `lua_resume()` takes (L, nargs) in the 5.1 API of this fork, and the error
** object left on a coroutine's stack by a failed resume is not printed for the
** fork because the 5.1 API does not move it to the caller. The five statuses,
** the stack shapes and the __close bookkeeping are what the diff compares.
**
** Also deliberate here and absent from the reference (which unwinds the frames
** of its own caller): resetting the running thread is refused. That is case 6,
** compiled only for the fork.
*/

#include <stdio.h>
#include <string.h>

#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

static void dump(lua_State *L, const char *label)
{
  int i, top = lua_gettop(L);
  printf("%s: top=%d", label, top);
  for (i = 1; i <= top && i <= 3; i++)
    printf(" [%d]=%s:%s", i, luaL_typename(L, i),
           lua_tostring(L, i) ? lua_tostring(L, i) : lua_typename(L, lua_type(L, i)));
  printf("\n");
}

/* Compiles `src` onto the stack of `L` (a thread that is not running). */
static int compile(lua_State *L, const char *src)
{
  int st = luaL_loadstring(L, src);
  if (st != LUA_OK) printf("compile failed: %s\n", lua_tostring(L, -1));
  return st;
}

/* Runs `src` on the main state, leaving any result on its stack. */
static int run_main(lua_State *L, const char *src)
{
  int st = compile(L, src);
  if (st != LUA_OK) return st;
  return lua_pcall(L, 0, 1, 0);
}

/* lua_resume() has the 5.1 signature here and the 5.4 one in the reference;
** the probe only needs the status, so both collapse to one call. */
static int resume1(lua_State *co, lua_State *L, int nargs)
{
#ifdef LUAJIT_VERSION
  (void)L;
  return lua_resume(co, nargs);
#else
  int nres;
  return lua_resume(co, L, nargs, &nres);
#endif
}

#ifdef LUAJIT_VERSION
/* Called from Lua, so the state is running: the reset must be refused with a
** status and a message, and the stack of the caller must be left alone. */
static int reset_self(lua_State *L)
{
  int st = lua_resetthread(L);
  lua_pushfstring(L, "status %d, top %d: %s", st, lua_gettop(L) - 1,
                  lua_tostring(L, -1) ? lua_tostring(L, -1) : "no message");
  return 1;
}
#endif

int main(void)
{
  lua_State *L = luaL_newstate();
  luaL_openlibs(L);
#ifdef LUAJIT_VERSION
  lua_register(L, "reset_self", reset_self);
#endif

  /* 1. A fresh thread: reset is a no-op that reports LUA_OK. */
  lua_State *fresh = lua_newthread(L);
  printf("case1 fresh status=%d reset=%d\n", lua_status(fresh), lua_resetthread(fresh));
  lua_pop(L, 1);

  /* 2. A suspended thread with a pending to-be-closed variable. */
  lua_State *co = lua_newthread(L);
  compile(co, "closed = 0\n"
           "local x <close> = setmetatable({}, {__close = function(o, err)"
           "  closed = closed + 1; close_err = err end})\n"
           "coroutine.yield('yielded')\n"
           "return 'done'\n");
  {
    int st;
    lua_pushliteral(co, "arg");
    st = resume1(co, L, 1);
    printf("case2 resume status=%d\n", st);
  }
  printf("case2 closed-before=%s\n", lua_tostring(co, -1));
  {
    int st = lua_resetthread(co);
    printf("case2 reset=%d status=%d\n", st, lua_status(co));
    dump(co, "case2 stack");
    dump(L, "case2 main");
    run_main(L, "return tostring(closed) .. '/' .. tostring(close_err)");
    printf("case2 closed=%s\n", lua_tostring(L, -1));
    lua_pop(L, 1);
  }
  lua_pop(L, 1);

  /* 3. A thread that died with an error: reset reports that error. */
  run_main(L, "closed = 0");
  lua_State *dead = lua_newthread(L);
  compile(dead, "local x <close> = setmetatable({}, {__close = function(o, err)"
             "  closed = closed + 1 end})\n"
             "error('boom')\n");
  {
    int st;
    lua_pushliteral(dead, "arg");
    st = resume1(dead, L, 1);
#ifdef LUAJIT_VERSION
    printf("case3 resume status=%d\n", st);
#else
    printf("case3 resume status=%d err=%s\n", st, lua_tostring(dead, -1));
#endif
  }
  {
    int st = lua_resetthread(dead);
    printf("case3 reset=%d status=%d\n", st, lua_status(dead));
    dump(dead, "case3 stack");
    run_main(L, "return tostring(closed)");
    printf("case3 closed=%s\n", lua_tostring(L, -1));
    lua_pop(L, 1);
  }
  lua_pop(L, 1);

  /* 4. The __close metamethod itself raises while resetting. */
  run_main(L, "closed = 0");
  lua_State *bad = lua_newthread(L);
  compile(bad, "local x <close> = setmetatable({}, {__close = function()"
            "  closed = closed + 1; error('close-failed') end})\n"
            "coroutine.yield()\n");
  {
    int st;
    lua_pushliteral(bad, "arg");
    st = resume1(bad, L, 1);
    printf("case4 resume status=%d\n", st);
  }
  {
    int st = lua_resetthread(bad);
    printf("case4 reset=%d status=%d\n", st, lua_status(bad));
    dump(bad, "case4 stack");
    run_main(L, "return tostring(closed)");
    printf("case4 closed=%s\n", lua_tostring(L, -1));
    lua_pop(L, 1);
  }
  lua_pop(L, 1);

  /* 5. Resuming after a reset: the thread has no function to run any more. */
  {
    lua_State *re = lua_newthread(L);
    compile(re, "coroutine.yield()\n");
    lua_pushliteral(re, "arg");
    printf("case5 resume=%d\n", resume1(re, L, 1));
    printf("case5 reset=%d\n", lua_resetthread(re));
    { lua_pushliteral(re, "arg");
      printf("case5 resume-after=%d\n", resume1(re, L, 1)); }
    dump(L, "case5 main");
    lua_pop(L, 1);
  }

  /* 6. Resetting the thread that is calling is refused here (deliberate: the
  ** reference unwinds the frames of its own caller, which cannot be asked of
  ** a 5.1 API whose frames are not described by a to-be-closed list). Only
  ** the fork can be asked, hence the #ifdef. */
#ifdef LUAJIT_VERSION
  run_main(L, "return reset_self()");
  printf("case6 running: %s\n", lua_tostring(L, -1));
  lua_pop(L, 1);
#endif

  /* Reset twice, then reuse the same thread with a new function.
  ** The first reset closes in LIFO order, the second must be inert. */
  {
    lua_State *co = lua_newthread(L);
    int first, second, resumed;
    if (compile(co, "order=''\n"
          "local mt={__close=function(x) order=order..x[1] end}\n"
          "local a <close> = setmetatable({'a'},mt)\n"
          "local b <close> = setmetatable({'b'},mt)\n"
          "coroutine.yield()") || resume1(co,L,0) != LUA_YIELD) return 7;
    first = lua_resetthread(co);
    if (first || lua_gettop(co) || lua_status(co)) return 8;
    second = lua_resetthread(co);
    if (second || lua_gettop(co) || lua_status(co)) return 9;
    if (compile(co, "return order")) return 10;
    resumed = resume1(co,L,0);
    if (resumed || lua_gettop(co) != 1 || !lua_isstring(co,-1) ||
        strcmp(lua_tostring(co,-1),"ba")) return 11;
    printf("case7 resets=%d,%d resume=%d order=%s\n",
           first, second, resumed, lua_tostring(co,-1));
    lua_pop(L,1);
  }

  lua_close(L);
  return 0;
}
