/* Sonda minima do DEBT-077: struct de dois dobros devolvida por valor.
** A metade C e' o oraculo da ABI -- compilada pelo mesmo compilador cruzado
** do build, ela diz como o GCC realmente devolve `pair` (em FPRs, em GPRs ou
** por ponteiro oculto), sem depender do que o LuaJIT supoe.
*/
typedef struct { double x, y; } pair;

#ifdef ABI_PAIR_DIAG
unsigned int abi_seen[12];
#endif

pair abi_pair(double x, double y)
{
  pair p;
#ifdef ABI_PAIR_DIAG
  /* Diagnostico: o que a convencao C entregou em $a1/$a2/$a3 e em 16($sp)..28($sp). */
  __asm__ volatile(
    "sw $5, 0(%0)\n\t"
    "sw $6, 4(%0)\n\t"
    "sw $7, 8(%0)\n\t"
    "lw $t0, 16($sp)\n\t sw $t0, 12(%0)\n\t"
    "lw $t0, 20($sp)\n\t sw $t0, 16(%0)\n\t"
    "lw $t0, 24($sp)\n\t sw $t0, 20(%0)\n\t"
    "lw $t0, 28($sp)\n\t sw $t0, 24(%0)\n\t"
    "mfc1 $t0, $f12\n\t sw $t0, 28(%0)\n\t"
    "mfc1 $t0, $f14\n\t sw $t0, 36(%0)\n\t"
    : : "r"(abi_seen) : "t0", "memory");
#endif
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

#ifdef ABI_PAIR_DIAG
void abi_seen_get(unsigned int out[12])
{
  int i;
  for (i = 0; i < 12; i++) out[i] = abi_seen[i];
}
#endif

/* Outras assinaturas com ponteiro oculto, para fixar a regra geral de
** alocacao de argumentos de ponto flutuante no o32 com retorno de struct.
*/
pair abi_pdi(double x, int k)
{
  pair p;
  p.x = x; p.y = (double)k;
  return p;
}

pair abi_pid(int k, double x)
{
  pair p;
  p.x = (double)k; p.y = x;
  return p;
}

pair abi_pdd(double x, double y)
{
  pair p;
  p.x = x; p.y = y;
  return p;
}

/* Sem ponteiro oculto: conferir a regra de FPR vs GPR com inteiro na frente. */
double abi_id(int k, double x)
{
  return k + x;
}

double abi_di(double x, int k)
{
  return x + k;
}

double abi_ddi(double x, double y, int k)
{
  return x + y + k;
}
