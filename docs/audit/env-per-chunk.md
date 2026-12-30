# Provas do ADR-063

O [ADR-063](../compat/04-decisions.md#adr-063--_env-lexical-opt-in-por-chunk)
é o sucessor único do ADR-062. O número DEBT-063 pertence a outro catálogo.

## Origem e coletor

Em `fs_finish`, cada protótipo gerado pelo parser com `ls->envname` recebe
`LJ_GC_PROTO_ENV` em `GCproto.marked`. O bit 0x10 tem significado próprio
por tipo. Os usos em tabelas fracas e cdata só se aplicam aos respectivos
tipos. O registro de tabelas com finalizador usa 0x80. A asserção estática
exclui as cores (0x01, 0x02, 0x04) e os bits fixos (0x20, 0x40).

`lj_mem_newgco` usa `newwhite` antes da atribuição. O leitor de bytecode
recebe só a cor inicial. `white2gray`, `gray2black`, `black2gray`, `flipwhite`
e `makewhite` preservam o bit. A varredura dos sobreviventes usa `makewhite`.
Nem os flags de protótipo, nem o tamanho, nem a representação serializada
mudam. A recusa precede o strip e a emissão do cabeçalho. O teste mantém
funções vivas por duas coletas completas e inclui uma filha sem capturas.

## Reprodução em Linux x86-64

```sh
make -j4
TZ=UTC src/luajit test/run.lua
make inventory docscheck debtcheck
cc -Isrc test/tools/envdump.c src/libluajit.a -ldl -lm -o /tmp/envdump
/tmp/envdump
src/luajit test/tools/envdiff.lua > /tmp/env-jit
for version in 5.2.4 5.3.6 5.4.8 5.5.0
do
  make -C "../lua-$version" -j3 generic
  "../lua-$version/src/lua" test/tools/envdiff.lua > "/tmp/env-$version" || exit 1
  head -n "$(wc -l < "/tmp/env-$version")" /tmp/env-jit | diff -u - "/tmp/env-$version" || exit 1
done
```

Com as árvores oficiais de lua.org/ftp ao lado do fork, coincidiram 11/11
resultados por versão em 5.2.4, 5.3.6 e 5.4.8 e 15/15 em 5.5.0. Total de
48 comparações sem diferença. Os quatro casos adicionais usam `global`.
O modo das referências é `t`. No fork é `tE`. A política de dump, o modo
legado, `setfenv` e o evento de compilação são contratos locais, fora do
diferencial. O teste C verifica dois vetos sem chamada ao escritor e um
dump legado aceito.

Em UTC, 433 casos, 866 execuções, 856 aprovadas, dez ignoradas e zero
falhas. Com `XCFLAGS=-DLUAJIT_DISABLE_TABGC` o mesmo total inclui a prova
de que o finalizador não roda. Com `-DLUAJIT_DISABLE_LUA52LIB` foram 796
aprovações e 70 testes ignorados. As variantes usaram também `-g`.
Em America/Sao_Paulo o teste de data em `05_stdlib.lua:110` recebeu 1969
em vez de 1970 nos dois modos. A matriz manteve 62 OK, 7 parciais e 20 ausentes.

## A/B com asserções

A partir do checkout do PR, em diretórios temporários novos, usando o mesmo
compilador, runner e sonda para ambas as revisões e para a revisão do veto:

```sh
ulimit -c 0
for rev in 7519458e 2693890d HEAD
do
  dir=$(mktemp -d)
  git archive "$rev" | tar -x -C "$dir"
  make -C "$dir" -j5 XCFLAGS='-DLUA_USE_ASSERT -g' || exit 1
  for mode in t tE
  do
    "$dir/src/luajit" test/tools/envgc.lua "$mode"
    echo "$rev $mode exit=$?"
  done
done
```

| Revisão | t | tE | Primeira upvalue em tE |
|---|---:|---:|---|
| 7519458e, base | 134 | 134 | ausente |
| 2693890d, PR anterior | 134 | 134 | _ENV |
| PR com veto | 134 | 134 | _ENV |

Todas as execuções atingiram `lj_gc.c:71: gc_mark: mark of non-white object`.
A base ignora o modificador. O abort independe da presença do vínculo lexical.
O primeiro userdata entra em `gc_mark`, passa por `white2gray` e chega à
asserção de branco na primeira iteração do laço. Como controle adicional em
2693890d, deslocar a verificação e a transição externas para depois do ramo
de userdata, retornando ao fim desse ramo e mantendo as verificações internas,
produziu 0 em ambos os modos. O PR não altera esse caminho de userdata.
