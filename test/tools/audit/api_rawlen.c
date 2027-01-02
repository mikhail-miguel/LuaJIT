/* C API probe for lua_rawlen (Lua 5.2). */
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

int main(void)
{
  lua_State *L = luaL_newstate();
  if (L == NULL) return 2;
  luaL_openlibs(L);

  lua_pushstring(L, "abc");
  if (lua_rawlen(L, -1) != 3) return 3;
  lua_pop(L, 1);

  lua_createtable(L, 3, 0);
  lua_pushinteger(L, 1);
  lua_rawseti(L, -2, 1);
  lua_pushinteger(L, 2);
  lua_rawseti(L, -2, 2);
  lua_pushinteger(L, 3);
  lua_rawseti(L, -2, 3);
  if (lua_rawlen(L, -1) != 3) return 4;
  lua_pop(L, 1);

  void *ud = lua_newuserdata(L, 16);
  if (ud == NULL || lua_rawlen(L, -1) != 16) return 5;
  lua_pop(L, 1);

  lua_pushinteger(L, 42);
  if (lua_rawlen(L, -1) != 0) return 6;
  lua_close(L);
  puts("rawlen: string=3 table=3 userdata=16 number=0");
  return 0;
}
