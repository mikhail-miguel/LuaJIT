/* Sonda minima do DEBT-077: struct de dois dobros devolvida por valor.
** A metade C e' o oraculo da ABI -- compilada pelo mesmo compilador cruzado
** do build, ela diz como o GCC realmente devolve `pair` (em FPRs, em GPRs ou
** por ponteiro oculto), sem depender do que o LuaJIT supoe.
*/
typedef struct { double x, y; } pair;

pair abi_pair(double x, double y)
{
  pair p;
  p.x = x; p.y = y;
  return p;
}

double abi_pair_expected(void)
{
  pair p = abi_pair(1.5, -2.25);
  return p.x * 1000 + p.y;
}

/* Confere o caminho dos argumentos de ponto flutuante isoladamente. */
double abi_args(double x, double y)
{
  return x * 1000 + y;
}
