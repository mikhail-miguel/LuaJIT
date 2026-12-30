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

/* Diagnostico: o que a convencao C entregou realmente em $a1/$a2/$a3 e na
** area de argumentos de pilha. Só compila em mips32; nos outros alvos a
** sonda usa apenas as funcoes acima.
*/
#if defined(__mips__) && !defined(__mips64)
unsigned int abi_seen[7];

void abi_pair(double x, double y) __asm__("abi_pair_diag");

void abi_pair_diag(double x, double y)
{
  __asm__ volatile(
    "sw $5, 0(%0)\n\t"
    "sw $6, 4(%0)\n\t"
    "sw $7, 8(%0)\n\t"
    "lw $t0, 16($sp)\n\t sw $t0, 12(%0)\n\t"
    "lw $t0, 20($sp)\n\t sw $t0, 16(%0)\n\t"
    "lw $t0, 24($sp)\n\t sw $t0, 20(%0)\n\t"
    "lw $t0, 28($sp)\n\t sw $t0, 24(%0)\n\t"
    : : "r"(abi_seen) : "t0", "memory");
}

void abi_seen_get(unsigned int out[7])
{
  int i;
  for (i = 0; i < 7; i++) out[i] = abi_seen[i];
}
#endif
