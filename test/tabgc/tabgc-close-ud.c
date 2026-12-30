/* Oraculo C: ordem global entre userdata e tabelas no lua_close (DEBT-078). */
#include <assert.h>
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

static int step = 0;
static char seen[16][32];

static int mark(lua_State *L)
{
  const char *tag = lua_tostring(L, lua_upvalueindex(1));
  snprintf(seen[step++], sizeof(seen[0]), "%s", tag ? tag : "?");
  return 0;
}

/* Metatabela fixada em globals[global], deixada no topo da pilha. */
static void pushmt(lua_State *L, const char *tag, const char *global)
{
  lua_newtable(L);
  lua_pushstring(L, tag);
  lua_pushcclosure(L, mark, 1);
  lua_setfield(L, -2, "__gc");
  lua_pushvalue(L, -1);
  lua_setglobal(L, global);
}

static void addtab(lua_State *L, const char *tag, const char *global)
{
  pushmt(L, tag, global);
  lua_newtable(L);
  lua_insert(L, -2);  /* [table, mt] */
  lua_setmetatable(L, -2);
  lua_pop(L, 1);
}

static void addud(lua_State *L, const char *tag, const char *global)
{
  pushmt(L, tag, global);
  lua_newuserdata(L, 1);
  lua_insert(L, -2);  /* [ud, mt] */
  lua_setmetatable(L, -2);
  lua_pop(L, 1);
}

int main(void)
{
  int i;
  lua_State *L = luaL_newstate();
  if (!L) return 1;
  luaL_openlibs(L);
  addtab(L, "tab-A", "mta");
  addtab(L, "tab-B", "mtb");
  addud(L, "ud-A", "mtua");
  addtab(L, "tab-C", "mtc");
  addud(L, "ud-B", "mtub");
  assert(step == 0);  /* reachables must not be finalized */
  lua_close(L);
  for (i = 0; i < step; i++) printf("%d:%s ", i, seen[i]);
  putchar('\n');
  assert(step == 5);
  return 0;
}
