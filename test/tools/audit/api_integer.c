/* C API probe for lua_geti, lua_seti and lua_isinteger (Lua 5.3). */
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

static int seti_newindex(lua_State *L)
{
  lua_pushinteger(L, 99);
  lua_setglobal(L, "hit");
  return 0;
}

int main(void)
{
  lua_State *L = luaL_newstate();
  if (L == NULL) return 2;
  luaL_openlibs(L);

  lua_createtable(L, 3, 0);
  lua_pushinteger(L, 42);
  lua_seti(L, -2, 2);
  if (lua_geti(L, -1, 2) != LUA_TNUMBER) return 3;
  if (lua_tointeger(L, -1) != 42) return 4;
  lua_pop(L, 1);

  lua_pushinteger(L, 7);
  if (!lua_isinteger(L, -1)) return 5;
  lua_pop(L, 1);

  lua_pushnumber(L, 3.5);
  if (lua_isinteger(L, -1)) return 6;
  lua_pop(L, 1);

  lua_pushnumber(L, 3.0);
  if (!lua_isinteger(L, -1)) return 7;
  lua_pop(L, 1);

  lua_createtable(L, 0, 1);
  lua_createtable(L, 0, 1);
  lua_pushcfunction(L, seti_newindex);
  lua_setfield(L, -2, "__newindex");
  lua_setmetatable(L, -2);
  lua_pushinteger(L, 77);
  lua_seti(L, -2, 5);
  lua_pop(L, 1);
  lua_getglobal(L, "hit");
  if (lua_tointeger(L, -1) != 99) return 8;
  lua_close(L);
  puts("integer: geti=42 seti=ok isinteger=7/3.0 not3.5");
  return 0;
}
