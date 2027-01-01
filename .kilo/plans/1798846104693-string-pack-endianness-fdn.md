# Correção: endianness de `f`, `d` e `n` em `string.pack`/`string.unpack`

## Escopo

Corrigir apenas o tratamento de ordem de bytes dos formatos de ponto flutuante
`f` (float), `d` (double) e `n` (`lua_Number`, double neste build) em
`src/lib_strpack.c`, usando `<` (little-endian), `>` (big-endian) e `=` (nativo).
Manter intocados os demais formatos, o alinhamento, `string.packsize`, as
mensagens de erro e o comportamento nativo sem prefixo.

Não alterar o commit/PR sem validação; ao final, commitar e abrir PR contra a
branch base, sem mesclar.

## Causa confirmada no código

- `src/lib_strpack.c:321` (`lj_str_pack`, `case STRPACK_FLOAT`): converte para
  `float` e faz `memcpy` na linha 323, ignorando `packstate.islittle`.
- `src/lib_strpack.c:327-331` (`STRPACK_NUMBER`/`STRPACK_DOUBLE`): mesmo
  `memcpy` nativo.
- `src/lib_strpack.c:489-501` (`lj_str_unpack`): `memcpy` direto do input para
  `float`/`double`, ignorando a ordem pedida.
- Inteiros e comprimentos de string já passam por `strpack_writebits`/
  `strpack_readbits` com `packstate.islittle` (linhas 61-84, 310, 317, 353,
  426-438). O estado `islittle` é definido por `<`, `>`, `=` em
  `strpack_getoption` (241-243) e persiste entre opções.
- O Lua 5.4.9 de referência tem `copywithendian` e o chama nos casos
  `Kfloat`, `Knumber` e `Kdouble`, no pack e no unpack. Este port omitiu o
  helper e portou apenas os inteiros.
- O teste atual (`test/cases/53_strpack.lua:83-90`) só verifica `f`/`d` sem
  prefixo (nativo) e a linha 192 compara `>d` com outro `string.pack(">d")`,
  então não reproduz o bug. O nome/comentário "follow the native
  representation" deve deixar de implicar que prefixos explícitos foram
  testados.

Diagnóstico antes da correção (LE): `string.pack(">f", 1.5)` deve produzir
`3FC00000`, mas produz `0000C03F`; `string.unpack(">f", "3FC00000")` deve
retornar 1.5, mas não retorna. Em BE, o espelho (`<f`) falha.

## Implementação

1. Em `src/lib_strpack.c`, após a definição de `strpack_native` (~linha 175),
   adicionar:

   ```c
   /* Copy "size" bytes from "src" to "dest", reversing them when the
   ** requested endianness differs from the native one. */
   static void strpack_copywithendian(char *dest, const char *src,
                                     int size, int islittle)
   {
     int i;
     if (islittle == strpack_native.first)
       memcpy(dest, src, (size_t)size);
     else
       for (i = 0; i < size; i++)
         dest[i] = src[size - 1 - i];
   }
   ```

2. Em `lj_str_pack`, nos casos `STRPACK_FLOAT` e `STRPACK_NUMBER`/
   `STRPACK_DOUBLE`, substituir o `memcpy` por
   `strpack_copywithendian(chunk + written, (const char *)&value, size,
   packstate.islittle)`, mantendo `written += size`.
3. Em `lj_str_unpack`, nos mesmos casos, ler para uma variável local
   `float`/`double` e usar o helper com `data + position` e `size`, mantendo a
   checagem de bounds existente e `position += size`.
4. Manter `STRPACK_NUMBER` como `double` por enquanto: neste build
   `lua_Number` é double (`packsize("n") == 8`). Se o agente mudar para
   `lua_Number`, alinhar também `strpack_getoption` ('n') e a documentação;
   não misturar essa mudança com a correção de endianness sem necessidade.
5. Não mudar inteiros, `s`, `c`, `z`, `x`, `X`, `!`, `packsize` nem mensagens
   de erro.

## Testes

Adicionar em `test/cases/53_strpack.lua`, de forma portável (literais `<`/`>`
com bytes esperados independentes do host):

- pack `<f`/`>f` e `<d`/`>d` com 1.5, 0.1, -1.5, -0.0 e infinito; bytes:
  - float 1.5: LE `0000C03F`, BE `3FC00000`
  - double 1.5: LE `000000000000F83F`, BE `3FF8000000000000`
  - float 0.1: LE `CDCCCC3D`, BE `3DCCCCCC`
  - double 0.1: LE `9A9999999999B93F`, BE `3FB999999999999A`
  - float -1.5: LE `0000C0BF`, BE `BFC00000`
  - double -1.5: LE `000000000000F8BF`, BE `BFF8000000000000`
  - float -0.0: LE `00000080`, BE `80000000`
  - double -0.0: LE `0000000000000080`, BE `8000000000000000`
  - float inf: LE `0000807F`, BE `7F800000`
  - double inf: LE `000000000000F07F`, BE `7FF0000000000000`
- unpack dos mesmos bytes com `<f`/`>f`/`<d`/`>d`, verificando valores, ±0.0
  (via sinal de `1/v`) e posição retornada; `n` deve ter o mesmo layout de
  `d` neste build.
- round-trip pack/unpack no mesmo prefixo para valores exatos e `H.near` para
  0.1; cross-endian (`<f` unpackado como `>f`) não deve devolver o original.
- alinhamento: `b!4f`/`b!4d` com padding e `string.unpack` correspondente;
  `!4f`/`X` com float/double.
- troca de prefixo no meio: `<i2>f`, `>i2<f`, `<f>d`, `>f<d`, e unpack
  correspondente, verificando que inteiros não são afetados e que o estado
  persiste/altera como o formato diz.
- nativo/`=`: `string.pack("=f", v)` e sem prefixo devem ser iguais e
  corresponder a `<f` em LE ou `>f` em BE (derivar de `native_le`/`native_be`
  já existentes).
- `string.packsize("<f")`, `">f"`, `"<d"`, `">d"`, `"<n"`, `">n"` continuam
  4/4/8/8/8/8.
- não testar igualdade de NaN (payload não é garantido); infinito e ±0.0 são
  seguros.

Rodar no mínimo `test/cases/53_strpack.lua` e a suíte completa. Validar em LE
nativo e em BE (s390x/qemu ou ppc, se disponível); LE sozinho não cobre o
caminho `<` em BE. Se não houver BE disponível, registrar como limitação e
manter os literais explícitos para validação futura/CI.

## Riscos/regressões

- Mudança deliberada de bytes para prefixos opostos ao nativo (`>f` em LE,
  `<f` em BE); dados serializados com esse comportamento antigo não são
  compatíveis, mas eram não-conformes com o Lua 5.4.9.
- Não mudar no-prefix/`=`: nativo continua igual em LE e BE.
- NaN: não comparar por igualdade; testar infinito e ±0.0.
- Overflow de float (`string.pack("f", 1e300)`) é um desvio separado: a
  referência emite "float overflow"; este patch não altera isso sem decisão
  explícita.
- `n` vs `d`: este build tem `lua_Number` double; manter teste condicional ou
  documentar.
- Alinhamento/bounds: o helper lê/escreve `size` bytes; `getoption` garante
  `size == sizeof(float/double)` e o unpack já valida o resto do buffer.
- Compilar em 32 bits e rodar ASAN se viável; `string.pack` é C e não passa por
  fast path JIT, mas a suíte roda com JIT ligado/desligado.
- Atualizar a doc atual (`docs/compat/03-state.md`) e a nota de validação da
  release 3b, que hoje supera o que os testes cobriam; não reescrever histórico
  sem política do time.