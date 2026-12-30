/* Differential C-API probe for lua_copy (Lua 5.2).  Audit only. */
#include <stdio.h>

#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

static void dump_top(lua_State *L, const char *label)
{
  printf("%s top=%d type=%s value=%lld\n", label, lua_gettop(L),
         luaL_typename(L, -1), (long long)lua_tointeger(L, -1));
}

int main(void)
{
  lua_State *L = luaL_newstate();
  if (L == NULL) return 2;
  luaL_openlibs(L);

  lua_pushinteger(L, 42);
  lua_pushstring(L, "sentinel");
  lua_copy(L, -2, -1);
  if (lua_gettop(L) != 2 || lua_tointeger(L, -1) != 42) return 7;
  dump_top(L, "copy-top");

  lua_settop(L, 0);
  lua_pushinteger(L, 7);
  lua_pushinteger(L, 8);
  lua_copy(L, 1, 2);
  if (lua_tointeger(L, 1) != 7 || lua_tointeger(L, 2) != 7) return 8;
  printf("copy-middle first=%lld second=%lld\n",
         (long long)lua_tointeger(L, 1), (long long)lua_tointeger(L, 2));

  lua_settop(L, 0);
  lua_pushnil(L);
  lua_pushstring(L, "sentinel");
  lua_copy(L, -2, -1);
  if (!lua_isnil(L, -1)) return 9;
  dump_top(L, "copy-nil");

  /* An acceptable but absent source yields nil. An invalid destination
     violates the API precondition and cannot be tested as a Lua error. */
  if (!lua_checkstack(L, 257)) return 3;
  lua_settop(L, 0);
  lua_newtable(L);
  lua_copy(L, 1, -1);
  lua_settop(L, 256);
  lua_copy(L, -256, 256);
  if (!lua_istable(L, 1) || !lua_rawequal(L, 1, -1)) return 4;
  lua_copy(L, 257, -1);
  if (!lua_isnil(L, -1) || lua_gettop(L) != 256) return 5;
  lua_copy(L, 1, 256);
  lua_remove(L, 1);
  lua_gc(L, LUA_GCCOLLECT, 0);
  if (!lua_istable(L, -1) || lua_gettop(L) != 255) return 6;
  puts("copy-alias stack=256 absent=nil retained=table");
  lua_close(L);
  return 0;
}
