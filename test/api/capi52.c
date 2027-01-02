/*
** Testes C da API 5.2/5.3 aditiva (plano docs/compat/02-plan.md, etapa 8).
** Uso: capi52 on|off   (liga ou desliga o JIT antes dos testes)
** Saída TAP; status 0 se tudo passou.
*/
#include <stdio.h>
#include <string.h>
#include <math.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

static int fails = 0, n = 0;

static void check(int ok, const char *name)
{
  n++;
  printf("%s %d - %s\n", ok ? "ok" : "not ok", n, name);
  if (!ok) fails++;
}

static int open_mod(lua_State *L)
{
  lua_createtable(L, 0, 1);
  lua_pushinteger(L, 42);
  lua_setfield(L, -2, "v");
  return 1;
}
static int open_count = 0;
static int open_counted(lua_State *L)
{
  open_count++;
  return open_mod(L);
}

static int index_fn(lua_State *L)
{
  lua_pushliteral(L, "x");
  return 1;
}

static int le_mm(lua_State *L)
{
  lua_pushboolean(L, 1);
  return 1;
}

/* lua_newuserdatauv com nuvalue > 1 tem de lançar erro (limitação declarada). */
static int udata_two_uv(lua_State *L)
{
  lua_newuserdatauv(L, 8, 2);
  return 1;
}

static int run(lua_State *L, const char *code)
{
  return luaL_dostring(L, code) == 0;
}

int main(int argc, char **argv)
{
  lua_State *L = luaL_newstate();
  int jit_off = argc > 1 && strcmp(argv[1], "off") == 0;
  int top;
  if (!L) return 2;
  luaL_openlibs(L);
  if (jit_off) run(L, "jit.off()");
  printf("# modo: %s\n", jit_off ? "JIT desligado" : "JIT ligado");

  /* rawlen / absindex / isinteger */
  run(L, "return {1,2,3}");
  check(lua_rawlen(L, -1) == 3, "lua_rawlen(tabela de 3) == 3");
  lua_pop(L, 1);
  lua_pushliteral(L, "abcd");
  check(lua_rawlen(L, -1) == 4, "lua_rawlen(string 'abcd') == 4");
  lua_pop(L, 1);
  lua_pushinteger(L, 1); lua_pushinteger(L, 2); lua_pushinteger(L, 3);
  check(lua_absindex(L, -1) == 3, "lua_absindex(-1) == 3 com 3 valores");
  check(lua_absindex(L, LUA_REGISTRYINDEX) == LUA_REGISTRYINDEX, "lua_absindex preserva pseudoíndice");
  lua_settop(L, 0);
  lua_pushnumber(L, 3.0);  lua_pushnumber(L, 3.5);  lua_pushliteral(L, "3");
  check(lua_isinteger(L, 1) == 1, "lua_isinteger(3.0) == 1 (emulado)");
  check(lua_isinteger(L, 2) == 0, "lua_isinteger(3.5) == 0");
  check(lua_isinteger(L, 3) == 0, "lua_isinteger('3') == 0");
  lua_settop(L, 0);

  /* compare */
  lua_pushinteger(L, 1); lua_pushinteger(L, 1); lua_pushinteger(L, 2);
  check(lua_compare(L, 1, 2, LUA_OPEQ) == 1, "lua_compare EQ 1==1");
  check(lua_compare(L, 1, 3, LUA_OPLT) == 1, "lua_compare LT 1<2");
  check(lua_compare(L, 3, 1, LUA_OPLT) == 0, "lua_compare LT 2<1 falso");
  check(lua_compare(L, 1, 3, LUA_OPLE) == 1, "lua_compare LE 1<=2");
  check(lua_compare(L, 2, 2, LUA_OPLE) == 1, "lua_compare LE 1<=1");
  check(lua_compare(L, 3, 1, LUA_OPLE) == 0, "lua_compare LE 2<=1 falso");
  lua_settop(L, 0);
  lua_pushnumber(L, 0.0/0.0); lua_pushnumber(L, 0.0/0.0);
  check(lua_compare(L, 1, 2, LUA_OPLE) == 0, "lua_compare LE NaN<=NaN falso");
  lua_settop(L, 0);
  lua_createtable(L, 0, 0);
  lua_createtable(L, 0, 1);
  lua_pushcfunction(L, le_mm); lua_setfield(L, -2, "__le");
  lua_setmetatable(L, 1);
  lua_createtable(L, 0, 0);
  check(lua_compare(L, 1, 2, LUA_OPLE) == 1, "lua_compare LE usa __le");
  lua_settop(L, 0);

  /* rotate */
  lua_pushinteger(L, 1); lua_pushinteger(L, 2); lua_pushinteger(L, 3);
  lua_pushinteger(L, 4); lua_pushinteger(L, 5);
  lua_rotate(L, 1, 2);
  check(lua_tointeger(L, 1) == 4 && lua_tointeger(L, 2) == 5 &&
	lua_tointeger(L, 3) == 1 && lua_tointeger(L, 5) == 3,
	"lua_rotate(1,+2) -> [4,5,1,2,3]");
  lua_rotate(L, 1, -1);
  check(lua_tointeger(L, 1) == 5 && lua_tointeger(L, 5) == 4,
	"lua_rotate(1,-1) -> [5,1,2,3,4]");
  lua_settop(L, 0);

  /* geti / seti com metamétodos */
  run(L, "return setmetatable({}, {__index=function(t,k) return 'x' end,"
	 " __newindex=function(t,k,v) rawset(t, k, v .. '!') end})");
  lua_geti(L, 1, 7);
  check(lua_type(L, -1) == LUA_TSTRING && strcmp(lua_tostring(L, -1), "x") == 0,
	"lua_geti honra __index");
  lua_pop(L, 1);
  lua_pushliteral(L, "v");
  lua_seti(L, 1, 5);
  lua_rawgeti(L, 1, 5);
  check(strcmp(lua_tostring(L, -1), "v!") == 0, "lua_seti honra __newindex");
  lua_settop(L, 0);

  /* luaL_len */
  run(L, "return setmetatable({}, {__len=function() return 9 end})");
  check(luaL_len(L, 1) == 9, "luaL_len honra __len");
  lua_settop(L, 0);
  run(L, "return {1,2}");
  check(luaL_len(L, 1) == 2, "luaL_len tabela simples == 2");
  lua_settop(L, 0);

  /* luaL_tolstring */
  lua_pushnil(L);
  check(strcmp(luaL_tolstring(L, 1, NULL), "nil") == 0, "luaL_tolstring(nil)");
  lua_settop(L, 0);
  run(L, "return setmetatable({}, {__tostring=function() return 'T!' end})");
  check(strcmp(luaL_tolstring(L, 1, NULL), "T!") == 0, "luaL_tolstring usa __tostring");
  lua_settop(L, 0);
  run(L, "return setmetatable({}, {__name='Foo'})");
  check(strncmp(luaL_tolstring(L, 1, NULL), "Foo: ", 5) == 0, "luaL_tolstring usa __name");
  lua_settop(L, 0);

  /* luaL_getsubtable */
  lua_createtable(L, 0, 0);
  check(luaL_getsubtable(L, 1, "sub") == 0, "luaL_getsubtable cria");
  lua_pop(L, 1);
  check(luaL_getsubtable(L, 1, "sub") == 1, "luaL_getsubtable reaproveita");
  lua_settop(L, 0);

  /* luaL_requiref */
  luaL_requiref(L, "mymod", open_counted, 1);
  lua_getfield(L, -1, "v");
  check(lua_tointeger(L, -1) == 42 && open_count == 1, "luaL_requiref abre e define global");
  lua_settop(L, 0);
  lua_getglobal(L, "mymod");
  check(lua_istable(L, -1), "luaL_requiref glb=1 define a global");
  lua_settop(L, 0);
  luaL_requiref(L, "mymod", open_counted, 0);
  check(open_count == 1, "luaL_requiref não reabre módulo carregado");
  lua_settop(L, 0);

  /* pushglobaltable */
  lua_pushglobaltable(L);
  lua_getglobal(L, "_G");
  check(lua_rawequal(L, 1, 2), "lua_pushglobaltable == _G");
  lua_settop(L, 0);

  /* API 5.4 */
  {
    void *p = lua_newuserdatauv(L, 16, 1);
    check(p != NULL && lua_rawlen(L, -1) == 16, "lua_newuserdatauv(16, 1) tem tamanho 16");
    lua_settop(L, 0);
    lua_newuserdatauv(L, 4, 0);
    check(lua_type(L, -1) == LUA_TUSERDATA, "lua_newuserdatauv(4, 0) é userdata");
    lua_settop(L, 0);
    lua_pushcfunction(L, udata_two_uv);
    check(lua_pcall(L, 0, 1, 0) != 0, "lua_newuserdatauv(nuvalue=2) lança erro declarado");
    lua_settop(L, 0);
    check(lua_setcstacklimit(L, 10) == 200, "lua_setcstacklimit responde 200");
    {
      lua_State *T = lua_newthread(L);
      check(lua_closethread(T, NULL) == LUA_OK, "lua_closethread(thread novo, NULL) == LUA_OK");
      lua_settop(L, 0);
    }
  }

  (void)top; (void)index_fn;
  printf("1..%d\n", n);
  printf("# %s: %d falha(s)\n", fails ? "FALHOU" : "PASSOU", fails);
  lua_close(L);
  return fails ? 1 : 0;
}
