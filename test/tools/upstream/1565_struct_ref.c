/* Upstream issue #1565, "FFI: Copy of struct passed by reference not anchored
** during call (Win x64, ARM64)".
**
** Windows x64 and ARM64 pass a struct larger than a register pair as a
** reference to a copy the caller made. The copy that ccall_set_args() allocates
** has no reference from anywhere, so if the C function calls back into Lua and
** the GC runs, the copy can be collected while the callee still uses it.
**
** The function below takes such a struct by value, calls back into Lua and then
** checks the eight doubles. A non-zero return means the argument changed while
** the callback ran, which is what a collected-and-reused copy looks like.
**
** Licença: o COPYRIGHT do LuaJIT (MIT), como o resto da árvore. Origem: o
** `repro.c` do relato; este arquivo é o mesmo contrato, reescrito para a sonda.
*/

typedef struct { double v[8]; } Big1565;

int luajit_probe_changed(Big1565 big, void (*callback)(void))
{
  volatile Big1565 *arg = &big;
  int i;
  callback();
  for (i = 0; i < 8; i++)
    if (arg->v[i] != i + 1) return 1;
  return 0;
}

/* A segunda chamada por referência, viva ao mesmo tempo que a primeira: o
** callback chama esta de dentro, e é ela que separa uma âncora única de uma
** pilha de âncoras. Devolve nao-zero se os oito doubles mudaram.
*/
int luajit_probe_inner(Big1565 big)
{
  int i;
  for (i = 0; i < 8; i++)
    if (big.v[i] != i + 1) return 1;
  return 0;
}

/* A chamada de fora: chama o callback (que faz a de dentro) e depois confere os
** proprios oito doubles.
*/
int luajit_probe_outer(Big1565 big, void (*callback)(void))
{
  volatile Big1565 *arg = &big;
  int i;
  callback();
  for (i = 0; i < 8; i++)
    if (arg->v[i] != i + 1) return 1;
  return 0;
}
