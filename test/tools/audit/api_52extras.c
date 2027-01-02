/* C API probe for lua_absindex, lua_rotate, lua_compare and lua_pushglobaltable. */
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

int main(void)
{
  lua_State *L = luaL_newstate();
  if (L == NULL) return 2;
  luaL_openlibs(L);

  lua_pushinteger(L, 1);
  lua_pushinteger(L, 2);
  lua_pushinteger(L, 3);
  if (lua_absindex(L, -1) != 3) return 3;
  lua_rotate(L, 1, 1);
  if (lua_tointeger(L, 1) != 2 || lua_tointeger(L, 2) != 3 ||
      lua_tointeger(L, 3) != 1) return 4;

  lua_pushinteger(L, 4);
  if (lua_compare(L, -1, -2, LUA_OPEQ)) return 5;
  if (!lua_compare(L, 3, 1, LUA_OPLT)) return 6;
  if (!lua_compare(L, 3, 2, LUA_OPLE)) return 7;

  lua_settop(L, 0);
  lua_pushglobaltable(L);
  if (!lua_istable(L, -1)) return 8;
  lua_pushstring(L, "probe_global");
  lua_pushinteger(L, 55);
  lua_settable(L, -3);
  lua_getglobal(L, "probe_global");
  if (lua_tointeger(L, -1) != 55) return 9;

  lua_close(L);
  puts("52extras: absindex rotate compare globaltable");
  return 0;
}
