/* DEBT-066: compare the VM helper with the tagged fast-function result. */
#include <stdio.h>
#include <math.h>
#include "lj_obj.h"
#include "lj_vm.h"
#include "lauxlib.h"
#include "lualib.h"

static int check(lua_State *L, const char *name, double x, double raw)
{
  double result;
  int integer;
  lua_getglobal(L, "math");
  lua_getfield(L, -1, name);
  lua_pushnumber(L, x);
  lua_call(L, 1, 1);
  if (!tvisnumber(L->top-1)) {
    lua_pop(L, 2);
    return 1;
  }
  integer = tvisint(L->top-1);
  result = lua_tonumber(L, -1);
  printf("%s(%a) helper=%a tag=%s result=%a\n", name, x, raw,
         integer ? "int" : "double", result);
  lua_pop(L, 2);
  /* Observe the sign without prescribing a policy for the public API. */
  return raw != 0.0 || result != 0.0;
}

int main(void)
{
  lua_State *L = luaL_newstate();
  int failed;
  if (!L) return 2;
  luaL_openlibs(L);
  failed = check(L, "floor", -0.0, lj_vm_floor(-0.0));
  failed |= check(L, "ceil", -0.5, lj_vm_ceil(-0.5));
  failed |= check(L, "floor", 0.5, lj_vm_floor(0.5));
  lua_close(L);
  return failed;
}
