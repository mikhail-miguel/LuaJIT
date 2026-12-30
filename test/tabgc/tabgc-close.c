/* Oraculo C da drenagem de tabelas pendentes em lua_close (DEBT-078). */
#include <assert.h>
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

static int remaining = 1000;
static int finish(lua_State *L)
{
  lua_getfield(L, 1, "id");
  assert(lua_tointeger(L, -1) == remaining);
  remaining--;
  return 0;
}

int main(void)
{
  int i;
  lua_State *L = luaL_newstate();
  if (!L) return 1;
  luaL_openlibs(L);
  lua_newtable(L);
  lua_pushcfunction(L, finish);
  lua_setfield(L, 1, "__gc");
  lua_newtable(L);
  for (i = 1; i <= 1000; i++) {
    lua_newtable(L);
    lua_pushinteger(L, i);
    lua_setfield(L, -2, "id");
    lua_pushvalue(L, 1);
    lua_setmetatable(L, -2);
    lua_rawseti(L, 2, i);
  }
  lua_setglobal(L, "roots");
  lua_gc(L, LUA_GCCOLLECT, 0);
  assert(remaining == 1000);
  lua_close(L);
  assert(remaining == 0);
  puts("PASS lua_close 1000");
  return 0;
}
