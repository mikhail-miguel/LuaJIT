/*
** Sonda: thread.exdata / thread.exdata2 e a API C correspondente (item 11 da
** fila do inventário de forks).
**
** Referência: openresty/luajit2 `c844a613` ("feature: implemented the new Lua
** and C API functions for thread exdata") para thread.exdata, `lua_setexdata`
** e `lua_getexdata`, e `341aded9` ("feature: added new Lua API functions
** thread.exdata2 as well as C API funcs lua_getexdata2 and lua_setexdata2")
** para a segunda metade. Árvores de trabalho em /tmp/orig11 (c844a613) e
** /tmp/orig11b (6c78faaa, que já traz o conserto de `lua_resetthread`).
**
** Como compilar e rodar (a partir da raiz de cada árvore, depois de `make`):
**
**   cc -I src -o /tmp/exd_fork probe.c src/libluajit.a -lm -ldl -lpthread
**   cc -I src -o /tmp/exd_orig probe.c src/libluajit.a -lm -ldl -lpthread
**   /tmp/exd_fork > /tmp/exd_fork.out; /tmp/exd_orig > /tmp/exd_orig.out
**   diff /tmp/exd_fork.out /tmp/exd_orig.out
**
** A saída tem de ser **idêntica** nas duas árvores: o contrato é o mesmo
** ponteiro opaco por thread, herdado pela corrotina filha e independente entre
** pai e filho. Nada aqui depende de layout de estrutura, então não há seção
** divergente por construção (ao contrário da sonda do item 9).
**
** Seção 1 — o estado nasce com os dois ponteiros nulos.
** Seção 2 — ida e volta pela API C, e independência entre os dois campos.
** Seção 3 — lua_newthread() herda os dois ponteiros; gravar no filho não muda
**   o pai, e gravar no pai depois não muda o filho (o campo é copiado, não
**   compartilhado).
** Seção 4 — a biblioteca Lua enxerga o mesmo ponteiro que a API C gravou, e
**   `require "thread.exdata"` funciona num estado aberto por luaL_openlibs().
*/

#include <stdio.h>

#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

/* Endereços fixos, ímpares e distintos: se o campo vazar para o outro, a
** comparação de ponteiro denuncia na hora. */
static char anchor1, anchor2, anchor3, anchor4;

static const char *ptr_str(void *p)
{
  static char buf[2][32];
  static int i = 0;
  i = (i + 1) & 1;
  if (p == NULL)
    snprintf(buf[i], sizeof(buf[i]), "NULL");
  else if (p == &anchor1) snprintf(buf[i], sizeof(buf[i]), "anchor1");
  else if (p == &anchor2) snprintf(buf[i], sizeof(buf[i]), "anchor2");
  else if (p == &anchor3) snprintf(buf[i], sizeof(buf[i]), "anchor3");
  else if (p == &anchor4) snprintf(buf[i], sizeof(buf[i]), "anchor4");
  else snprintf(buf[i], sizeof(buf[i]), "%p", p);
  return buf[i];
}

int main(void)
{
  lua_State *L = luaL_newstate();
  lua_State *co;

  printf("== secao 1: estado novo\n");
  printf("main.exdata  = %s\n", ptr_str(lua_getexdata(L)));
  printf("main.exdata2 = %s\n", ptr_str(lua_getexdata2(L)));

  printf("== secao 2: ida e volta pela API C\n");
  lua_setexdata(L, &anchor1);
  lua_setexdata2(L, &anchor2);
  printf("main.exdata  = %s\n", ptr_str(lua_getexdata(L)));
  printf("main.exdata2 = %s\n", ptr_str(lua_getexdata2(L)));
  lua_setexdata(L, &anchor2);
  printf("troca: exdata = %s, exdata2 = %s\n",
         ptr_str(lua_getexdata(L)), ptr_str(lua_getexdata2(L)));
  lua_setexdata(L, &anchor1);
  lua_setexdata2(L, &anchor2);

  printf("== secao 3: heranca em lua_newthread()\n");
  co = lua_newthread(L);
  printf("co.exdata    = %s\n", ptr_str(lua_getexdata(co)));
  printf("co.exdata2   = %s\n", ptr_str(lua_getexdata2(co)));
  lua_setexdata(co, &anchor3);
  lua_setexdata2(co, &anchor4);
  printf("co: exdata = %s, exdata2 = %s\n",
         ptr_str(lua_getexdata(co)), ptr_str(lua_getexdata2(co)));
  printf("main depois do filho: exdata = %s, exdata2 = %s\n",
         ptr_str(lua_getexdata(L)), ptr_str(lua_getexdata2(L)));
  lua_setexdata(L, &anchor4);
  printf("main gravou: exdata = %s, exdata2 = %s\n",
         ptr_str(lua_getexdata(L)), ptr_str(lua_getexdata2(L)));
  printf("co depois do pai: exdata = %s, exdata2 = %s\n",
         ptr_str(lua_getexdata(co)), ptr_str(lua_getexdata2(co)));
  lua_pop(L, 1);

  printf("== secao 4: a biblioteca Lua ve o mesmo ponteiro\n");
  luaL_openlibs(L);
  lua_setexdata(L, &anchor3);
  lua_setexdata2(L, &anchor4);
  /* Os dois endereços vão para o mundo Lua como light userdata: assim a
  ** comparação é de igualdade e não de valor impresso, que muda com a
  ** aleatorização de endereços do processo. */
  lua_pushlightuserdata(L, &anchor3);
  lua_setglobal(L, "anchor3");
  lua_pushlightuserdata(L, &anchor4);
  lua_setglobal(L, "anchor4");
  printf("C: exdata = %s, exdata2 = %s\n",
         ptr_str(&anchor3), ptr_str(&anchor4));
  if (luaL_dostring(L,
        "local ffi = require 'ffi'\n"
        "local e1 = require 'thread.exdata'\n"
        "local e2 = require 'thread.exdata2'\n"
        "print('lua: exdata  == anchor3', e1() == ffi.cast('void *', anchor3))\n"
                "print('lua: exdata2 == anchor4', e2() == ffi.cast('void *', anchor4))\n"
        "print('lua: estavel', e1() == e1(), e2() == e2())\n"
        "print('lua: nargs', select('#', e1()), select('#', e1(ffi.new('uintptr_t', 0))))\n") != LUA_OK) {
    printf("erro: %s\n", lua_tostring(L, -1));
    lua_close(L);
    return 1;
  }

  lua_close(L);
  return 0;
}
