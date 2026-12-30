/*
** Sonda: lua_hash() e lua_hashstring() (item 9 da fila do inventário de forks).
**
** Referência: tarantool/luajit `b8587faf` ("Introduce lua_hashstring function
** for getting a hash used in luajit"), árvore completa em
** refs/remotes/fork/tarantool_luajit. As duas funções são API C, então a sonda
** é um programa: o mesmo arquivo compilado contra o libluajit.a de cada árvore.
**
** Como compilar e rodar (a partir da raiz de cada árvore, depois de `make`):
**
**   cc -I src -o /tmp/hash_fork probe.c src/libluajit.a -lm -ldl -lpthread
**   cc -I src -o /tmp/hash_tt   probe.c src/libluajit.a -lm -ldl -lpthread
**
** Seção 1 — lua_hash(): é a função sem semente, e por isso os valores têm de
**   ser **idênticos** nas duas árvores. É a prova de que o algoritmo portado é
**   o da origem.
**
** Seção 2 — lua_hashstring(): propriedades. Também tem de ser idêntica: igual
**   string dá igual hash, o valor é estável, strings diferentes dão hashes
**   diferentes, e o hash da string vazia é o mesmo.
**
** Seção 3 — lua_hashstring(): valores em hexadecimal. Estes **não** são
**   comparáveis entre as árvores, e a diferença é declarada na ADR-048: nesta
**   árvore o hash da tabela de strings é chaveado (LUAJIT_SECURITY_STRHASH e a
**   semente de global_State), enquanto a origem usa o hash sem semente. Para a
**   seção ser reprodutível, esta árvore é construída com
**   `-DLUAJIT_SECURITY_PRNG=0`, que fixa a semente do PRNG global e portanto a
**   do hash; a origem não tem semente, então ali os valores não mudam de run
**   para run de qualquer jeito.
*/

#include <stdio.h>
#include <string.h>

#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

/* Entradas fixas: vazia, curtas, no limite de 4 bytes, médias, longas,
** com NUL embutido e com byte alto. */
static const char *const cases[] = {
  "",
  "a", "b", "ab", "abc", "abcd", "abcde", "abcdef",
  "abcdefgh", "abcdefghi", "abcdefghij", "abcdefghijk", "abcdefghijkl",
  "abcdefghijklm",
  "0123456789012345678901234567890123456789",       /* 40 bytes */
  "01234567890123456789012345678901234567890",      /* 41 bytes */
  "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
  "a\0b", "a\0b\0c", "\0",
  "\xff\xfe\xfd\xfc", "\x80\x81\x82\x83\x84",
  "The quick brown fox jumps over the lazy dog",
  "x",
};

#define NCASES ((int)(sizeof(cases)/sizeof(cases[0])))

static const uint32_t lens[] = {
  0, 1, 1, 2, 3, 4, 5, 6, 8, 9, 10, 11, 12, 13, 40, 41, 68, 3, 5, 1, 4, 5, 43, 1
};

static void push_case(lua_State *L, int i)
{
  lua_pushlstring(L, cases[i], (size_t)lens[i]);
}

int main(void)
{
  lua_State *L = luaL_newstate();
  int i;

  if (!L) { printf("no state\n"); return 1; }

  printf("== 1 lua_hash (sem semente)\n");
  for (i = 0; i < NCASES; i++)
    printf("%2d len=%2u %08x\n", i, (unsigned)lens[i],
	   (unsigned)lua_hash(cases[i], lens[i]));

  printf("== 2 lua_hashstring (propriedades)\n");
  /* Dois pushes da mesma string, intercalados com outra, para provar que o
  ** valor não depende do momento do push. */
  push_case(L, 4);
  push_case(L, 7);
  push_case(L, 4);
  printf("igual: %d\n",
	 lua_hashstring(L, -1) == lua_hashstring(L, -3));
  printf("estavel: %d\n",
	 lua_hashstring(L, -2) == lua_hashstring(L, -2));
  printf("limpa pilha: ");
  lua_settop(L, 0);
  printf("%d\n", lua_gettop(L));
  /* Strings diferentes: quantos pares têm hashes diferentes. */
  for (i = 0; i < NCASES; i++) push_case(L, i);
  {
    int diff = 0, total = 0;
    int a, b;
    for (a = 1; a <= NCASES; a++) {
      for (b = a+1; b <= NCASES; b++) {
	total++;
	if (lua_hashstring(L, a) != lua_hashstring(L, b)) diff++;
      }
    }
    printf("distintos: %d de %d\n", diff, total);
  }
  printf("vazia (%d): %08x\n", NCASES+1, (unsigned)lua_hashstring(L, 1));
  lua_settop(L, 0);
  /* Uma segunda leitura da mesma string depois de um monte de interning. */
  push_case(L, 7);
  printf("mesma depois de intern: %d\n",
	 lua_hashstring(L, -1) == lua_hashstring(L, -1));

  printf("== 3 lua_hashstring (valores; diferem entre arvores, ver ADR-048)\n");
  lua_settop(L, 0);
  for (i = 0; i < NCASES; i++) {
    push_case(L, i);
    printf("%2d %08x\n", i, (unsigned)lua_hashstring(L, -1));
    lua_settop(L, 0);
  }

  lua_close(L);
  return 0;
}
