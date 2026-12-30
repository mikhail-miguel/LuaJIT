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
  dump_top(L, "copy-top");

  lua_settop(L, 0);
  lua_pushinteger(L, 7);
  lua_pushinteger(L, 8);
  lua_copy(L, 1, 2);
  printf("copy-middle first=%lld second=%lld\n",
         (long long)lua_tointeger(L, 1), (long long)lua_tointeger(L, 2));

  lua_settop(L, 0);
  lua_pushnil(L);
  lua_pushstring(L, "sentinel");
  lua_copy(L, -2, -1);
  dump_top(L, "copy-nil");

  lua_close(L);
  return 0;
}
