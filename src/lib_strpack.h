/*
** Declarations for the string.pack / string.unpack / string.packsize family.
** Copyright (C) 2005-2026 Mike Pall. See Copyright Notice in luajit.h
**
** The implementation lives in lib_strpack.c. It is registered from
** luaopen_string as three ordinary C functions (not LuaJIT fast functions),
** because the format interpreter is not on any hot path and keeping it out of
** the fast-function table leaves the string library layout unchanged.
**
** Each function returns the number of results it pushed, in the usual C API
** calling convention, and raises only through luaL_error/luaL_argerror.
*/

#ifndef lib_strpack_h
#define lib_strpack_h

#include "lua.h"

/* string.pack(format, value...) -> binary string. */
int lj_str_pack(lua_State *L);
/* string.packsize(format) -> size in bytes of the fixed-length layout. */
int lj_str_packsize(lua_State *L);
/* string.unpack(format, data [, position]) -> values..., next position. */
int lj_str_unpack(lua_State *L);

#endif
