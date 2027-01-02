/* C API probe for Lua 5.2 auxiliary functions. */
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#include <string.h>

static int open_probe(lua_State *L)
{
  lua_createtable(L, 0, 1);
  lua_pushinteger(L, 42);
  lua_setfield(L, -2, "answer");
  return 1;
}

static int tostring_probe(lua_State *L)
{
  lua_pushliteral(L, "tostring-ok");
  return 1;
}

int main(void)
{
  lua_State *L = luaL_newstate();
  if (L == NULL) return 2;
  luaL_openlibs(L);

  luaL_requiref(L, "aux_probe", open_probe, 1);
  lua_getfield(L, -1, "answer");
  if (lua_tointeger(L, -1) != 42) return 3;
  lua_pop(L, 2);

  lua_createtable(L, 3, 0);
  lua_pushinteger(L, 1);
  lua_rawseti(L, -2, 1);
  lua_pushinteger(L, 2);
  lua_rawseti(L, -2, 2);
  lua_pushinteger(L, 3);
  lua_rawseti(L, -2, 3);
  if (luaL_len(L, -1) != 3) return 5;

  lua_createtable(L, 0, 1);
  lua_newtable(L);
  lua_pushcfunction(L, tostring_probe);
  lua_setfield(L, -2, "__tostring");
  lua_setmetatable(L, -2);

  lua_settop(L, 0);
  lua_newtable(L);
  lua_pushinteger(L, 1);
  lua_setfield(L, -2, "__tostring");
  lua_pop(L, 1);
  lua_createtable(L, 0, 1);
  lua_newtable(L);
  lua_pushcfunction(L, tostring_probe);
  lua_setfield(L, -2, "__tostring");
  lua_setmetatable(L, -2);
  size_t len = 0;
  const char *s = luaL_tolstring(L, -1, &len);
  if (!s || len != 11 || memcmp(s, "tostring-ok", 11) != 0) return 6;
  lua_pop(L, 1);

  lua_pushglobaltable(L);
  lua_newtable(L);
  lua_setfield(L, -2, "aux_sub");
  lua_pop(L, 1);
  lua_pushglobaltable(L);
  if (!luaL_getsubtable(L, -1, "aux_sub")) return 7;
  lua_close(L);
  puts("aux52: requiref len tolstring getsubtable");
  return 0;
}
