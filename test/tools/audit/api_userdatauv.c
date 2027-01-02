/* Partial Lua 5.4 C API probe for one userdata user value. */
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

int main(void)
{
  lua_State *L = luaL_newstate();
  if (L == NULL) return 2;
  luaL_openlibs(L);

  void *p = lua_newuserdatauv(L, 16, 1);
  if (p == NULL) return 3;
  lua_pushinteger(L, 42);
  if (lua_setiuservalue(L, -2, 1) != 1) return 4;
  if (lua_getiuservalue(L, -1, 1) != LUA_TNUMBER) return 5;
  if (lua_tointeger(L, -1) != 42) return 6;

  lua_pop(L, 1);
  if (lua_getiuservalue(L, -1, 2) != LUA_TNIL) return 7;

  lua_close(L);
  puts("userdatauv: slot1=42 slot2=nil");
  return 0;
}
