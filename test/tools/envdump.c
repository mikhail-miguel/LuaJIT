#include "lua.h"
#include "lauxlib.h"
#include <assert.h>
#include <string.h>
static int calls;
static int writer(lua_State *L, const void *p, size_t n, void *ud) {
  ++calls;
  return 0;
}
int main(void) {
  lua_State *L = luaL_newstate();
  const char *s = "return function() return 1 end";
  assert(!luaL_loadbufferx(L,s,strlen(s),"=E","tE"));
  assert(lua_dump(L,writer,NULL) && !calls);
  lua_call(L,0,1);
  assert(lua_dump(L,writer,NULL) && !calls);
  assert(!luaL_loadbufferx(L,s,strlen(s),"=legacy","t"));
  assert(!lua_dump(L,writer,NULL) && calls);
  lua_close(L);
}
