#!/usr/bin/env python3
"""Normaliza a saída do gdb para a sonda do `luajit-gdb.py`.

Duas coisas mudam de run para run e não dizem nada sobre o depurador:

* **endereços** — com ASLR, ponteiros aparecem com 12 dígitos hexadecimais e
  viram `ADDR`. Valores pequenos (0x1234, 0x5678, 0x1 de um `hmask`) **não** são
  tocados: são eles que provam que `lj-exdata` leu o campo certo;
* **números do alocador** — `total`, `threshold`, `debt` e `estimate` dependem
  do estado do alocador no instante da parada, então viram `N`. O resto
  (contagem de objetos, `sweepstr`, `stepmul`) é determinístico.

Uma terceira coisa é ordenada em vez de descartada: os nós da parte hash de uma
tabela (`lj-tab`) saem na ordem da tabela, que depende da semente do hash de
strings desta árvore (`LUAJIT_SECURITY_STRHASH`). As linhas de nó de um mesmo
bloco são ordenadas por texto, depois de normalizadas, para que a sonda compare
o **conteúdo** do hash e não a ordem em que ele caiu.

Também são descartadas as linhas que são ruído do gdb e não da sonda: avisos de
auto-load, eco do fonte da linha do breakpoint e o próprio anúncio do
breakpoint (que traz a linha do fonte, que muda quando o fonte muda).
"""

import re
import sys

ADDRESS = re.compile(r'0x[0-9a-f]{9,}')
ALLOC = re.compile(r'^(\t(?:total|threshold|debt|estimate)): \d+$')

DROP = (
    re.compile(r'^warning: '),
    re.compile(r'^\[New Thread'),
    re.compile(r'^\[Thread '),
    re.compile(r'^Breakpoint \d+ at '),
    re.compile(r'^Breakpoint \d+(\.\d+)?, '),
    re.compile(r'^To enable execution of this file'),
    re.compile(r'^line to your configuration file'),
    re.compile(r'^To completely disable this security protection'),
    re.compile(r'^For more information about this security protection'),
    re.compile(r'^"Auto-loading safe path" section'),
    re.compile(r'^\tinfo "\(gdb\)Auto-loading safe path"'),
    re.compile(r'^\tadd-auto-load-safe-path '),
    re.compile(r'^\tset auto-load safe-path '),
    re.compile(r'^[0-9]+\t'),          # eco do fonte da linha parada
    re.compile(r'^$'),
)


# Linha de nó da parte hash de uma tabela, como `lj-tab` a imprime.
NODE = re.compile(r'^\S+: \{ .* \} => \{ .* \}; next = ')
# O encadeamento (`next`) depende da ordem em que as chaves caíram no hash, que
# a semente aleatória desta árvore decide. O conteúdo do nó fica; o elo vira
# NEXT.
NEXT = re.compile(r'; next = (?:ADDR|0x0)$')


def main():
    lines = []
    for line in sys.stdin:
        line = line.rstrip('\n')
        if any(p.match(line) for p in DROP):
            continue
        line = ALLOC.sub(r'\1: N', ADDRESS.sub('ADDR', line))
        lines.append(NEXT.sub('; next = NEXT', line))

    # Ordena cada bloco consecutivo de nós de hash, preservando o resto.
    out, block = [], []
    for line in lines:
        if NODE.match(line):
            block.append(line)
            continue
        if block:
            out.extend(sorted(block))
            block = []
        out.append(line)
    out.extend(sorted(block))

    print('\n'.join(out))


if __name__ == '__main__':
    main()
