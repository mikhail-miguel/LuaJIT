# Cobertura das linhas de C medidas pela suíte

Gerado por `make coverage` (`tools/docs/coverage.sh`). **Não é portão de
CI**: o portão continua sendo a suíte; este arquivo é a medida de
DEBT-027, reproduzível por um comando.

* Compilador: `gcc (Debian 12.2.0-14+deb12u1) 12.2.0`
* gcov: `gcov (Debian 12.2.0-14+deb12u1) 12.2.0`
* Suíte: `524 tests, 524 passed, 0 failed, 0 skipped (on+off)`
* Instrumentação: `TARGET_CFLAGS="--coverage -O1"` e `HOST_CFLAGS="--coverage -O1"`

## Resumo

| medida | valor |
|--------|-------|
| arquivos com contadores | 67 |
| linhas instrumentadas | 22301 |
| cobertura de linhas do conjunto | **56.3 %** |
| arquivos abaixo de 50 % | 22 |

A soma é a média ponderada pelo número de linhas de cada arquivo, com as
porcentagens que o gcov imprime (uma casa decimal); é uma leitura de
ordem de grandeza, não um número de precisão artificial.

## Arquivos abaixo de 50 % (22)

| arquivo | linhas (%) | linhas |
|---------|------------|--------|
| `lib_bit.c` | 5.8 | 52 |
| `lib_buffer.c` | 3.3 | 182 |
| `lib_debug.c` | 31.9 | 235 |
| `lib_ffi.c` | 17.6 | 431 |
| `lib_jit.c` | 37.3 | 327 |
| `lib_package.c` | 48.1 | 262 |
| `lj_api.c` | 47.7 | 694 |
| `lj_carith.c` | 14.6 | 233 |
| `lj_ccall.c` | 0.0 | 164 |
| `lj_ccallback.c` | 0.0 | 157 |
| `lj_cconv.c` | 5.6 | 378 |
| `lj_cdata.c` | 20.3 | 143 |
| `lj_clib.c` | 14.3 | 91 |
| `lj_cparse.c` | 20.7 | 1053 |
| `lj_crecord.c` | 0.0 | 1070 |
| `lj_ctype.c` | 48.8 | 287 |
| `lj_ffrecord.c` | 50.0 | 921 |
| `lj_opt_fold.c` | 40.3 | 1017 |
| `lj_opt_narrow.c` | 30.7 | 215 |
| `lj_profile.c` | 5.1 | 78 |
| `lj_serialize.c` | 0.0 | 251 |
| `luajit.c` | 30.0 | 320 |

## Todos os arquivos medidos

| arquivo | linhas (%) | linhas |
|---------|------------|--------|
| `lj_ccall.c` | 0.0 | 164 |
| `lj_ccallback.c` | 0.0 | 157 |
| `lj_crecord.c` | 0.0 | 1070 |
| `lj_serialize.c` | 0.0 | 251 |
| `lib_buffer.c` | 3.3 | 182 |
| `lj_profile.c` | 5.1 | 78 |
| `lj_cconv.c` | 5.6 | 378 |
| `lib_bit.c` | 5.8 | 52 |
| `lj_clib.c` | 14.3 | 91 |
| `lj_carith.c` | 14.6 | 233 |
| `lib_ffi.c` | 17.6 | 431 |
| `lj_cdata.c` | 20.3 | 143 |
| `lj_cparse.c` | 20.7 | 1053 |
| `luajit.c` | 30.0 | 320 |
| `lj_opt_narrow.c` | 30.7 | 215 |
| `lib_debug.c` | 31.9 | 235 |
| `lib_jit.c` | 37.3 | 327 |
| `lj_opt_fold.c` | 40.3 | 1017 |
| `lj_api.c` | 47.7 | 694 |
| `lib_package.c` | 48.1 | 262 |
| `lj_ctype.c` | 48.8 | 287 |
| `lj_ffrecord.c` | 50.0 | 921 |
| `lj_debug.c` | 51.0 | 386 |
| `lj_bcwrite.c` | 52.4 | 227 |
| `lj_opt_mem.c` | 56.5 | 496 |
| `lib_aux.c` | 57.5 | 193 |
| `lib_os.c` | 60.3 | 121 |
| `lj_dispatch.c` | 61.0 | 274 |
| `lj_str.c` | 62.2 | 185 |
| `lj_strscan.c` | 62.5 | 243 |
| `lj_strfmt_num.c` | 63.5 | 318 |
| `lj_lex.c` | 65.1 | 275 |
| `lj_bcread.c` | 65.5 | 220 |
| `lib_base.c` | 65.6 | 395 |
| `lj_err.c` | 68.2 | 321 |
| `lj_prng.c` | 68.2 | 22 |
| `lj_snap.c` | 69.2 | 478 |
| `lj_meta.c` | 69.5 | 243 |
| `lj_buf.c` | 70.3 | 165 |
| `lj_mcode.c` | 70.7 | 116 |
| `lib_io.c` | 70.8 | 264 |
| `lj_vmmath.c` | 73.5 | 34 |
| `lj_asm.c` | 74.8 | 1030 |
| `lj_opt_sink.c` | 74.8 | 135 |
| `lj_load.c` | 75.4 | 69 |
| `lj_trace.c` | 76.1 | 452 |
| `lj_alloc.c` | 76.3 | 414 |
| `lj_record.c` | 76.5 | 1504 |
| `lj_strfmt.c` | 78.5 | 330 |
| `lib_string.c` | 80.0 | 375 |
| `lj_obj.c` | 81.2 | 16 |
| `lj_opt_loop.c` | 81.6 | 201 |
| `lj_lib.c` | 82.2 | 197 |
| `lib_math.c` | 83.9 | 112 |
| `lj_udata.c` | 84.8 | 33 |
| `lj_tab.c` | 85.7 | 343 |
| `lj_func.c` | 85.9 | 99 |
| `lj_parse.c` | 85.9 | 1860 |
| `lj_ir.c` | 87.2 | 218 |
| `lj_vmevent.c` | 87.5 | 32 |
| `lj_state.c` | 88.2 | 304 |
| `lib_table.c` | 89.1 | 156 |
| `lj_gc.c` | 91.8 | 473 |
| `lib_utf8.c` | 97.1 | 140 |
| `lib_strpack.c` | 98.3 | 230 |
| `lib_init.c` | 100.0 | 11 |
| `lj_opt_dce.c` | 100.0 | 30 |
