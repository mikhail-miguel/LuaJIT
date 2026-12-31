#!/usr/bin/env python3
"""Render the read-only compatibility audit from its raw evidence.

This is an audit/reporting tool.  It does not change LuaJIT source or the
versioned compatibility matrix.  The raw JSON is the evidence source; the
Markdown files are derived views.  Run from the repository root with Python 3.
"""
from __future__ import annotations

import hashlib
import html
import json
import re
import subprocess
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RAW_PATH = ROOT / "docs/audit/divergence-results.json"
OUT_JSON = ROOT / "docs/audit/matrix-triage.json"
MATRIX_PATH = ROOT / "docs/compat/matrix.md"
DATA = json.loads(RAW_PATH.read_text(encoding="utf-8"))
C = "COMPORTAMENTO_CONFIRMADO"
D = "DESVIO"
I = "COBERTURA_INSUFICIENTE"
REF = {"LUA52": "lua52", "LUA53": "lua53", "LUA54": "lua54-9", "LUA55": "lua55"}
REFNAME = {
    "fork": "fork", "lua52": "Lua 5.2.4", "lua53": "Lua 5.3.6",
    "lua54-8": "Lua 5.4.8", "lua54-9": "Lua 5.4.9", "lua55": "Lua 5.5.1",
}

# Dedicated atual tests.  A test file is evidence for the behavior it actually
# exercises, not for the whole Lua version.  The harness summary is kept in the
# raw JSON; these paths are the specific behavior evidence used below.
TESTED = {
    "LUA52-IO-READ-L": ["test/cases/52_base.lua", "isolated:LUA52-IO-READ-L", "targeted:io_star_l_repro"],
    "LUA52-COLLECTGC-OPTS": ["test/cases/52_base.lua", "isolated:LUA52-COLLECTGC-OPTS"],
    "LUA52-ENV": ["test/cases/52_base.lua", "isolated:LUA52-ENV"],
    "LUA52-GOTO": ["test/cases/regression/07_language.lua", "isolated:LUA52-GOTO"],
    "LUA52-ESC-Z": ["test/cases/regression/07_language.lua", "isolated:LUA52-ESC-Z"],
    "LUA52-ESC-HEX": ["test/cases/regression/07_language.lua", "isolated:LUA52-ESC-HEX"],
    "LUA52-HEXFLOAT": ["test/cases/regression/07_language.lua", "isolated:LUA52-HEXFLOAT"],
    "LUA52-LEN-TABLE": ["test/cases/52_meta.lua", "test/cases/regression/20_meta52_vm.lua", "isolated:LUA52-LEN-TABLE"],
    "LUA52-GC-TABLE": ["test/cases/regression/23_tabgc_default.lua", "test/cases/52_base.lua", "isolated:LUA52-GC-TABLE"],
    "LUA52-PAIRS": ["test/cases/52_meta.lua", "test/cases/regression/20_meta52_vm.lua", "isolated:LUA52-PAIRS"],
    "LUA52-RAWLEN": ["test/cases/52_base.lua", "isolated:LUA52-RAWLEN"],
    "LUA52-LOAD-STR": ["test/cases/52_base.lua", "isolated:LUA52-LOAD-STR"],
    "LUA52-LOAD-ENV-OK": ["test/cases/52_base.lua", "isolated:LUA52-LOAD-ENV-OK"],
    "LUA52-LOAD-ENV": ["test/cases/52_base.lua", "isolated:LUA52-LOAD-ENV"],
    "LUA52-XPCALL-ARGS": ["test/cases/52_base.lua", "test/cases/regression/04_errors.lua", "isolated:LUA52-XPCALL-ARGS"],
    "LUA52-ASSERT-EXTRA": ["test/cases/52_base.lua", "isolated:LUA52-ASSERT-EXTRA"],
    "LUA52-TABLE-PACK": ["test/cases/52_table.lua", "isolated:LUA52-TABLE-PACK"],
    "LUA52-TABLE-UNPACK": ["test/cases/52_table.lua", "isolated:LUA52-TABLE-UNPACK"],
    "LUA52-REP-SEP": ["test/cases/52_string.lua", "test/cases/regression/05_stdlib.lua", "isolated:LUA52-REP-SEP"],
    "LUA52-FMT-Q-INF": ["test/cases/52_string.lua", "isolated:LUA52-FMT-Q-INF"],
    "LUA52-FMT-S-MT": ["test/cases/52_string.lua", "isolated:LUA52-FMT-S-MT"],
    "LUA52-UNPACK-INDEX": ["test/cases/52_table.lua", "isolated:LUA52-UNPACK-INDEX"],
    "LUA52-LOAD-MODE": ["test/cases/52_base.lua", "isolated:LUA52-LOAD-MODE"],
    "LUA52-USERVALUE-ANY": ["test/cases/52_base.lua", "isolated:LUA52-USERVALUE-ANY"],
    "LUA52-SEARCHERS": ["test/cases/52_base.lua", "test/cases/legacy_surface.lua", "isolated:LUA52-SEARCHERS"],
    "LUA52-RUNNING": ["test/cases/52_base.lua", "test/cases/regression/03_coroutines.lua", "isolated:LUA52-RUNNING"],
    "LUA52-ISYIELDABLE": ["test/cases/regression/03_coroutines.lua", "isolated:LUA52-ISYIELDABLE", "isolated:isyieldable"],
    "LUA52-GETUSERVALUE": ["test/cases/52_base.lua", "isolated:LUA52-GETUSERVALUE"],
    "LUA52-GETINFO-FIELDS": ["test/cases/regression/04_errors.lua", "isolated:LUA52-GETINFO-FIELDS"],
    "LUA52-GETLOCAL-VARARG": ["test/cases/52_base.lua", "isolated:LUA52-GETLOCAL-VARARG"],
    "LUA52-OS-EXIT-BOOL": ["test/tools/audit/freshness_probe.lua", "isolated:LUA52-OS-EXIT-BOOL"],
    "LUA53-IDIV": ["test/cases/53_idiv.lua", "isolated:LUA53-IDIV", "isolated:idivzero"],
    "LUA53-IDIV-CDATA": ["test/cases/53_cdata_idiv.lua", "isolated:LUA53-IDIV-CDATA"],
    "LUA53-IDIV-MM": ["test/cases/53_idiv.lua", "test/cases/53_cdata_idiv.lua", "isolated:LUA53-IDIV-MM"],
    "LUA53-STRING-PACK": ["test/cases/53_strpack.lua", "isolated:LUA53-STRING-PACK"],
    "LUA53-MATH-RANDOM": ["test/cases/53_math.lua", "isolated:LUA53-MATH-RANDOM"],
    "LUA53-MATH-TYPE": ["test/cases/53_math_type.lua", "isolated:LUA53-MATH-TYPE"],
    "LUA53-UTF8": ["test/cases/53_utf8.lua", "isolated:LUA53-UTF8"],
    "LUA53-UTF8-CHARPTN": ["test/cases/53_utf8.lua", "isolated:LUA53-UTF8-CHARPTN"],
    "LUA53-IPARIS-INDEX": ["test/cases/53_ipairs.lua", "isolated:LUA53-IPARIS-INDEX"],
    "LUA54-CLOSE": ["test/cases/54_tbc.lua", "test/cases/regression/12_deviations.lua", "isolated:LUA54-CLOSE"],
    "LUA54-CONST": ["test/cases/54_tbc.lua", "isolated:LUA54-CONST"],
    "LUA54-NIL-ERROR": ["test/cases/54_lib.lua", "isolated:LUA54-NIL-ERROR", "isolated:nilerror"],
    "LUA54-WARN": ["test/cases/54_lib.lua", "isolated:LUA54-WARN"],
    "LUA54-CORO-CLOSE": ["test/cases/54_lib.lua", "test/cases/regression/12_deviations.lua", "isolated:LUA54-CORO-CLOSE"],
    "LUA54-RANDOM-INT": ["test/cases/53_math.lua", "isolated:LUA54-RANDOM-INT"],
    "LUA54-CSTACKLIMIT": ["test/cases/54_lib.lua", "isolated:LUA54-CSTACKLIMIT"],
    "LUA54-NAME-TOSTRING": ["test/cases/54_lib.lua", "isolated:LUA54-NAME-TOSTRING"],
    "LUA54-IO-READ-N": ["test/cases/regression/05_stdlib.lua", "isolated:LUA54-IO-READ-N", "targeted:io_read_zero_eof_repro"],
    "LUA55-GLOBAL-KW": ["test/cases/55_global.lua", "isolated:LUA55-GLOBAL-KW"],
    "LUA55-GLOBAL-CONST": ["test/cases/55_global.lua", "isolated:LUA55-GLOBAL-CONST"],
    "LUA55-CALL-CHAIN": ["test/cases/55_callchain.lua", "isolated:LUA55-CALL-CHAIN"],
    "LUA55-TABLE-CREATE": ["test/cases/55_table_create.lua", "isolated:LUA55-TABLE-CREATE"],
}

# Partial behavior is deliberately not promoted on the basis of a presence or
# one-sample probe.  These entries retain whatever useful evidence does exist.
PARTIAL = {
    "LUA52-IO-LINES-FMT": ["isolated:LUA52-IO-LINES-FMT", "test/cases/regression/05_stdlib.lua"],
    "LUA52API-COPY": ["c_api:copy"],
    "LUA53-BITOPS": ["isolated:LUA53-BITOPS", "test/cases/regression/18_shift_mask.lua"],
    "LUA53-ESC-U": ["isolated:LUA53-ESC-U"],
    "LUA53-TABLE-MOVE": ["isolated:LUA53-TABLE-MOVE"],
    "LUA53-MATH-FLOOR-INT": ["isolated:LUA53-MATH-FLOOR-INT", "test/cases/regression/13_math_round_sign.lua"],
    "LUA53-REMOVED-ALIASES": ["isolated:LUA53-REMOVED-ALIASES", "test/cases/legacy_surface.lua"],
    "LUA54-FOR-READONLY": ["isolated:LUA54-FOR-READONLY", "test/cases/regression/10_for_assign.lua", "ci:flags_lua55compat"],
    "LUA54-GC-GENERATIONAL": ["test/cases/54_lib.lua", "isolated:LUA54-GC-GENERATIONAL"],
    "LUA54API-RESETTHREAD": ["c_api:resetthread", "test/cases/54_resetthread.lua"],
}
PRESENCE = {
    "LUA52-SEARCHPATH": ["isolated:LUA52-SEARCHPATH"],
    "LUA52-UPVALUEID": ["isolated:LUA52-UPVALUEID"],
}

# Coverage is independent of the verdict.  A row can have a tested behavior and
# still have an observed difference; it can also have a difference and insufficient
# coverage for the rest of the contract.
INSUF = {}
for key in ("LUA54-GC-GENERATIONAL", "LUA54API-RESETTHREAD"):
    TESTED[key] = PARTIAL.pop(key)
for key in ("LUA53-MATH-RANDOM", "LUA54-GC-GENERATIONAL"):
    TESTED[key].append("test/tools/audit/remaining.lua")
TESTED["LUA54API-RESETTHREAD"].append("test/tools/refprobe/resetthread.c")


# In-scope observed/pinned deviations.  These are audit findings, not functional
# corrections.  A pinned deviation can coexist with sufficient tests for the
# behavior that the test actually pins.
D_IDS = {
    "LUA52-TABLE-UNPACK", "LUA52-UNPACK-INDEX",
    "LUA52-USERVALUE-ANY", "LUA52-GETLOCAL-VARARG",
    "LUA52-COLLECTGC-OPTS", "LUA53-STRING-PACK", "LUA53-MATH-RANDOM",
    "LUA53-MATH-TYPE", "LUA53-IPARIS-INDEX",
    "LUA54-CLOSE", "LUA54-CORO-CLOSE", "LUA54-GC-GENERATIONAL",
    "LUA54API-RESETTHREAD", "LUA55-GLOBAL-KW", "LUA55-CALL-CHAIN",
}
I_IDS = set()
D_IDS.update({
    "LUA53-BITOPS", "LUA53-TABLE-MOVE", "LUA53-MATH-FLOOR-INT",
    "LUA53-REMOVED-ALIASES", "LUA54-RANDOM-INT",
})

# Explicit declarations, with their scope.  "documentado" means the test records
# a known difference but does not use the literal BEHAVIOUR-PIN tag.
PINS = {
    "LUA52-UNPACK-INDEX": ("fixado", ["test/cases/52_table.lua"], "DEBT-028: table.unpack segue __index como Lua 5.3.6. Lua 5.2.4 usa lua_rawgeti"),
    "LUA52-COLLECTGC-OPTS": ("fixado", ["test/cases/52_base.lua"], "ADR-019: coletor sempre incremental. Lua 5.2.4 troca o modo e retorna zero"),
    "LUA52-USERVALUE-ANY": ("desvio deliberado", ["test/cases/52_base.lua"], "DEBT-029/ADR-038 ratificado pelo proprietário. Aceita qualquer valor desde Lua 5.3. Lua 5.2.4 exige tabela ou nil."),
    "LUA52-ENV": ("fora_do_escopo_optico", ["test/cases/regression/12_deviations.lua"], "local _ENV sem E é desvio declarado separado; não é falha do modo tE"),
    "LUA52-TABLE-UNPACK": ("fixado", ["test/cases/52_table.lua"], "BEHAVIOUR-PIN: comprimento padrão raw e rejeição de argumento não-tabela"),
    "LUA52-GETLOCAL-VARARG": ("fixado", ["test/cases/52_base.lua"], "BEHAVIOUR-PIN: tail call com parâmetros fixos devolve nil"),
    "LUA53-STRING-PACK": ("documentado", ["test/cases/53_strpack.lua"], "limite acima de 2^53 é documentado; a sonda não isola lexer de pack"),
    "LUA53-MATH-RANDOM": ("documentado", ["test/cases/53_math.lua"], "limite de precisão é declarado; contagens de PRNG não provam bits"),
    "LUA53-MATH-TYPE": ("fixado", ["test/cases/53_math_type.lua"], "declared deviation para números inteiros acima de 2^53"),
    "LUA53-UTF8-CHARPTN": ("documentado", ["test/cases/53_utf8.lua"], "ADR-064: %z inclui NUL sem mudar o motor de padrões"),
    "LUA53-IPARIS-INDEX": ("fixado", ["test/cases/53_ipairs.lua"], "BEHAVIOUR-PIN: término devolve zero resultados em vez de um nil"),
    "LUA54-CLOSE": ("fixado", ["test/cases/regression/12_deviations.lua", "test/cases/54_tbc.lua"], "yield em __close é recusado; DEBT-053 não é reaberto por uma sonda não reproduzida"),
    "LUA54-CORO-CLOSE": ("fixado", ["test/cases/regression/12_deviations.lua"], "__close roda na thread que fecha, não na corrotina fechada"),
    "LUA54-FOR-READONLY": ("fixado_fora_da_build_padrao", ["test/cases/regression/10_for_assign.lua"], "escrita no for é fixada na build padrão; a flag segue a regra da 5.5.1"),
    "LUA54-GC-GENERATIONAL": ("fixado", ["test/cases/54_lib.lua"], "declared deviation ADR-019: collector sempre incremental"),
    "LUA54API-RESETTHREAD": ("fixado", ["test/cases/54_resetthread.lua"], "diferenças de thread/resume são deliberadas e documentadas"),
    "LUA55-GLOBAL-KW": ("fixado", ["test/cases/55_global.lua"], "declared deviation para declaração duplicada; existing global também difere"),
    "LUA55-CALL-CHAIN": ("fixado", ["test/cases/55_callchain.lua"], "BEHAVIOUR-PIN: argumentos dos chamáveis intermediários"),
    "LUA55-TABLE-CREATE": ("fora_do_escopo_funcional", ["test/cases/55_table_create.lua", "test/cases/regression/12_deviations.lua"], "DEBT-052: texto '?' é desvio de erro, não do comportamento funcional de table.create"),
}

# Additional directed evidence.  The first item is the semantic reading; the
# second is the evidence reference and the third is a concise explanation.
EXTRA = {
    "LUA52-ENV": ("fora_do_escopo_optico", ["targeted:env_default"], "sem modo, local _ENV dá nil no fork e 42 na 5.2.4; fica fora do contrato óptico tE"),
    "LUA52-TABLE-UNPACK": ("diferente_em_sonda_auxiliar", ["isolated:unpack_default_len"], "fork=0 valores; Lua 5.2.4=2 valores nil,nil; o teste fixa o uso do comprimento raw"),
    "LUA52-GETLOCAL-VARARG": ("diferente_em_sonda_dirigida", ["targeted:getlocal_tail_repro"], "tail call com parâmetros fixos dá nil no fork contra (*vararg) na referência; o teste fixa esse caso"),
    "LUA52-IO-READ-L": ("escopo_confirmado", ["targeted:io_star_l_repro"], "*L preserva a quebra nos seis; L sem asterisco é rejeitado como na 5.2.4"),
    "LUA52-IO-READ-L_EXTRA": ("", [], ""),
    "LUA53-STRING-PACK": ("diferente_em_sonda_dirigida", ["targeted:pack_small_repro"], "literal 2^53+1 segue caminhos diferentes; a sonda não isola lexer de pack nem implica endian"),
    "LUA53-MATH-RANDOM": ("diferente_de_interface", ["targeted:random0_interface_repro", "targeted:random0_bits_repro"], "fork e 5.4 aceitam random(0); 5.2/5.3 rejeitam. A distribuição odd/big é não conclusiva para precisão"),
    "LUA53-UTF8": ("fora_do_escopo_5_5", ["targeted:utf8_offset_arity_repro"], "a aridade de 5.5 difere, mas não reescreve a linha 5.3"),
    "LUA53-REMOVED-ALIASES": ("diferenca_intencional_de_presenca", ["test/cases/legacy_surface.lua"], "a diferença contra 5.3 é a compatibilidade legada intencional; os quatro aliases foram exercitados"),
    "LUA53-UTF8-CHARPTN": ("equivalente_no_escopo", ["isolated:utf8_nul", "isolated:utf8pattern"], "NUL incluído via %z. O texto difere e a faixa segue Lua 5.4.9"),
    "LUA53-IPARIS-INDEX": ("diferente_em_sonda_dirigida", ["targeted:ipairs_stop_repro"], "no término, fork devolve zero resultados; Lua 5.3/5.4 devolve um nil"),
    "LUA54-CLOSE": ("diferente_em_sonda_dirigida", ["targeted:close_yield_repro", "targeted:close_jit_loop_repro"], "yield em __close difere; o probe JIT atual não reproduziu o defeito histórico"),
    "LUA54-CORO-CLOSE": ("diferente_em_sonda_dirigida", ["targeted:coroclose_running_repro"], "__close vê a thread que fecha no fork; a referência vê a corrotina fechada"),
    "LUA54-RANDOM-INT": ("interface_separada", ["targeted:random0_interface_repro", "targeted:random0_bits_repro"], "random(0) não é random(m,n); a sonda de bits não é oráculo semântico"),
    "LUA55-GLOBAL-KW": ("diferente_em_sondas_dirigidas", ["isolated:LUA55-GLOBAL-KW-EXISTING", "targeted:global_duplicate_repro"], "existing global é aceito no fork; duplicado falha na compilação contra erro em execução na 5.5"),
    "LUA55-CALL-CHAIN": ("diferente_em_sonda_auxiliar", ["isolated:LUA55-CALL-CHAIN-ARGS"], "a cadeia passa argumentos diferentes dos intermediários; o teste fixa esse desvio"),
    "LUA55-TABLE-CREATE": ("fora_do_escopo_funcional", ["targeted:table_create_name_repro"], "somente o nome da função no erro difere ('?' contra 'create'); DEBT-052 fica separado"),
}
EXTRA.pop("LUA52-IO-READ-L_EXTRA")

SCOPE = {
    "LUA53-MATH-RANDOM": "intervalos, argumentos e random(0), sem inferência sobre bits ou distribuição",
    "LUA54-GC-GENERATIONAL": "modo anterior, opções repetidas e inválidas, sem coletor geracional",
    "LUA54API-RESETTHREAD": "casos comuns, ordem de fechamento, reset repetido e reutilização em x86-64",
    "LUA52-ENV": "modo óptico tE, closures e política de dump; não inclui _ENV padrão sem E",
    "LUA52-GC-TABLE": "build padrão com tabgc ligado; não generaliza para builds desabilitadas",
    "LUA52-ISYIELDABLE": "comportamento da extensão no fork; Lua 5.2.4 não fornece o mesmo oráculo",
    "LUA52-IO-READ-L": "forma L sem asterisco; *L é evidência separada",
    "LUA53-IDIV": "x86-64 e PPC32 sob QEMU 10.0.13",
    "LUA53-IDIV-MM": "x86-64 e PPC32 sob QEMU 10.0.13",
    "LUA53-UTF8": "funções utf8 da 5.3 testadas no fork; aridade 5.5 fica separada",
    "LUA54-CLOSE": "fechamento básico e yield; cobertura JIT específica não é generalizada",
    "LUA55-TABLE-CREATE": "comportamento funcional de table.create; texto de erro DEBT-052 fica separado",
}

# Parse and validate the versioned matrix without modifying it.
MATRIX_ROWS = []
ALL_MATRIX = []
for line in MATRIX_PATH.read_text(encoding="utf-8").splitlines():
    m = re.match(r"\|\s*(OK|PARTIAL|ABSENT)\s*\|\s*`([^`]+)`\s*\|\s*([^|]+)\|", line)
    if not m:
        continue
    item = {"matrix_status": m.group(1), "id": m.group(2), "area": m.group(3).strip()}
    ALL_MATRIX.append(item)
    if m.group(1) in ("OK", "PARTIAL") and m.group(2).startswith("LUA5"):
        MATRIX_ROWS.append(item)
assert len(ALL_MATRIX) == 89
assert Counter(x["matrix_status"] for x in ALL_MATRIX) == {"OK": 63, "PARTIAL": 6, "ABSENT": 20}
assert len(MATRIX_ROWS) == 65
assert len({x["id"] for x in MATRIX_ROWS}) == 65
IDS = {x["id"] for x in MATRIX_ROWS}
assert IDS == (set(TESTED) | set(PARTIAL) | set(PRESENCE) | set(D_IDS) | set(I_IDS)), (IDS - (set(TESTED) | set(PARTIAL) | set(PRESENCE) | set(D_IDS) | set(I_IDS)), (set(TESTED) | set(PARTIAL) | set(PRESENCE) | set(D_IDS) | set(I_IDS)) - IDS)

# Raw evidence invariants.
assert len(DATA["scenarios"]) == 103
assert len(DATA["results"]) == 103
assert sum(len(v) for v in DATA["results"].values()) == 618
for scenario, by_runtime in DATA["results"].items():
    assert set(by_runtime) == set(DATA["runtimes"]), scenario
    for record in by_runtime.values():
        assert record.get("returncode") == 0, (scenario, record)
        assert not record.get("timed_out"), scenario
        assert record.get("stderr") == "", (scenario, record.get("stderr"))
assert len(DATA["suite_files"]["records"]) == 50
assert DATA["full_suite"]["summary"] == ["866 tests, 856 passed, 0 failed, 10 skipped (on+off)"]
assert "targeted_repro" not in DATA
for name, case in DATA["targeted"]["cases"].items():
    assert isinstance(case.get("source"), str) and case["source"].strip(), name
    assert case["runtimes"], name


def clean_output(value: str, limit: int = 260) -> str:
    value = value.strip().replace("\n", " / ")
    return value if len(value) <= limit else value[: limit - 1] + "…"


def behavior_for(row_id: str) -> dict:
    if row_id in TESTED:
        return {"status": "testado", "evidence": TESTED[row_id], "note": "teste dedicado/atual para o escopo declarado"}
    if row_id in PARTIAL:
        status = "amostra_C" if row_id == "LUA52API-COPY" else "parcial"
        return {"status": status, "evidence": PARTIAL[row_id], "note": "há evidência, mas não cobertura integral do contrato"}
    if row_id in PRESENCE:
        return {"status": "presença", "evidence": PRESENCE[row_id], "note": "somente presença/tipo; não comprova comportamento"}
    # This should be unreachable after the set assertions, but keeps the renderer
    # honest if a new matrix row is added without a review.
    return {"status": "não_revisado", "evidence": [], "note": "linha nova sem revisão semântica"}


def raw_difference(row_id: str) -> dict:
    if row_id == "LUA52API-COPY":
        rec = DATA["c_api"]["copy"]
        return {"status": "idêntica_em_tres_casos", "evidence": ["c_api:copy"], "detail": "saída C idêntica em top/middle/nil; amostra, não contrato integral"}
    if row_id == "LUA54API-RESETTHREAD":
        rec = DATA["c_api"]["resetthread"]
        return {"status": "diferente_no_raw", "evidence": ["c_api:resetthread"], "detail": "raw difere no caso 3 e no caso 6 exclusivo; após normalização limitada, casos comuns são idênticos"}
    if row_id not in DATA["results"]:
        return {"status": "sem_sonda", "evidence": [], "detail": "nenhuma sonda isolada principal"}
    by_runtime = DATA["results"][row_id]
    ref = REF[row_id[:5]]
    fork_out = by_runtime["fork"]["stdout"]
    ref_out = by_runtime[ref]["stdout"]
    same = fork_out == ref_out
    surface = any(token in fork_out + ref_out for token in ("NO_LIBRARY", "NO_FFI", "NO_MATH_TYPE"))
    if same:
        status = "nenhuma_na_sonda_principal"
    elif surface:
        status = "diferenca_de_superficie_ou_oraculo"
    else:
        status = "diferente"
    detail = "saída idêntica na sonda principal" if same else f"fork={clean_output(fork_out)}; {REFNAME[ref]}={clean_output(ref_out)}"
    return {"status": status, "evidence": [f"isolated:{row_id}"], "detail": detail, "fork_stdout": fork_out, "reference_stdout": ref_out, "reference": ref}


# Keep the original isolated runs separate from the expanded contracts.
CONTRACTS = DATA["contracts_pr9"]
for key, case in CONTRACTS.items():
    evidence = (["test/tools/audit/api_copy.c", "Makefile"] if key == "LUA52API-COPY"
                else ["test/tools/audit/contracts.lua", "test/cases/audit_contracts.lua"])
    TESTED[key] = TESTED.get(key, PARTIAL.pop(key, PRESENCE.pop(key, []))) + evidence
    SCOPE[key] = (DATA["ppc_recheck"] if key == "LUA53-IDIV-CDATA" else case)["scope"]
    if key in D_IDS:
        PINS[key] = ("documentado", evidence, case["scope"])


def make_row(item: dict) -> dict:
    row_id = item["id"]
    behavior = behavior_for(row_id)
    difference = raw_difference(row_id)
    extra = EXTRA.get(row_id)
    if extra:
        status, evidence, note = extra
        difference["evidence"] = difference.get("evidence", []) + evidence
        difference["detail"] = (difference["detail"] + "; " if difference.get("detail") else "") + note
        if status.startswith("fora_do_escopo"):
            difference["status"] = status
        elif difference["status"] == "nenhuma_na_sonda_principal":
            difference["status"] = status
        else:
            difference["status"] = difference["status"] + "+" + status
    if row_id in CONTRACTS:
        case = CONTRACTS[row_id]
        difference["evidence"].extend(TESTED[row_id][-2:])
        outcome = "igual" if case["fork"] == case["reference"] else "diferente"
        difference["status"] += "+contrato_" + outcome
        difference["detail"] += f"; contrato {case['version']} {outcome} (contracts_pr9)"
    pin_status, pin_evidence, pin_note = PINS.get(row_id, ("nenhum", [], ""))
    coverage_status = "insuficiente" if row_id in INSUF else "suficiente_para_o_escopo"
    verdict = D if row_id in D_IDS else I if row_id in I_IDS else C
    return {
        **item,
        "scope": SCOPE.get(row_id, "x86-64 atual; escopo comportamental declarado, não conformidade integral da versão"),
        "behavior": behavior,
        "difference": difference,
        "coverage": {"status": coverage_status, "note": INSUF.get(row_id, "cobertura suficiente para os casos diretamente revisados")},
        "declared_deviation": {"status": pin_status, "evidence": pin_evidence, "note": pin_note},
        "verdict": verdict,
    }


ROWS = [make_row(item) for item in MATRIX_ROWS]
BY_ID = {r["id"]: r for r in ROWS}
COUNTS = Counter(r["verdict"] for r in ROWS)
COVERAGE_COUNTS = Counter(r["coverage"]["status"] for r in ROWS)
BY_VERSION = {v: Counter(r["verdict"] for r in ROWS if r["id"].startswith(v)) for v in REF}

# Recompute the 66 LUA differential comparisons by scenario name.  Three of
# these are auxiliary Lua probes, not additional rows in the 65-row matrix.
LUA_IDS = [s for s in DATA["scenarios"] if s.startswith("LUA")]
DIFF_IDS = []
SAME_IDS = []
for scenario in LUA_IDS:
    by_runtime = DATA["results"][scenario]
    ref = REF[scenario[:5]]
    (SAME_IDS if by_runtime["fork"]["stdout"] == by_runtime[ref]["stdout"] else DIFF_IDS).append(scenario)
EXPECTED_DIFF = {
    "LUA52-COLLECTGC-OPTS", "LUA52-ISYIELDABLE",
    "LUA52-UNPACK-INDEX", "LUA52-USERVALUE-ANY", "LUA53-IDIV-CDATA", "LUA53-MATH-TYPE",
    "LUA53-REMOVED-ALIASES", "LUA53-STRING-PACK",
    "LUA54-GC-GENERATIONAL", "LUA55-CALL-CHAIN", "LUA55-CALL-CHAIN-ARGS",
    "LUA55-GLOBAL-KW-EXISTING", "LUA55-UTF8-OFFSET",
}
assert len(LUA_IDS) == 66 and len(SAME_IDS) == 53 and set(DIFF_IDS) == EXPECTED_DIFF

AUX_LUA = {
    "LUA55-CALL-CHAIN-ARGS": (D, "fork passa dois valores no segundo nível; Lua 5.5.1 passa três, incluindo o callable intermediário"),
    "LUA55-GLOBAL-KW-EXISTING": (D, "fork aceita declarar um global já existente; Lua 5.5.1 levanta erro"),
    "LUA55-UTF8-OFFSET": (D, "fork segue a aridade um índice de 5.3/5.4; Lua 5.5.1 devolve start e end"),
}
REVIEW = []
for scenario in sorted(DIFF_IDS):
    if scenario in BY_ID:
        r = BY_ID[scenario]
        REVIEW.append({"id": scenario, "verdict": r["verdict"], "rationale": r["difference"]["detail"], "evidence": r["difference"]["evidence"]})
    else:
        verdict, rationale = AUX_LUA[scenario]
        REVIEW.append({"id": scenario, "verdict": verdict, "rationale": rationale, "evidence": [f"isolated:{scenario}"]})
assert len(REVIEW) == 13

# Directed probes are auxiliary and never silently become matrix rows.  The
# oracle is named explicitly because some probes concern a different Lua version.
ORACLE = {
    "env_default": "lua52", "random0_bits_repro": "lua54-9", "random0_interface_repro": "lua53",
    "close_jit_loop_repro": "lua54-9", "coroclose_running_repro": "lua54-9",
    "close_yield_repro": "lua54-9", "pack_small_repro": "lua53",
    "utf8_offset_arity_repro": "lua55", "io_read_zero_eof_repro": "lua54-9",
    "io_star_l_repro": "lua52", "table_create_name_repro": "lua55",
    "global_duplicate_repro": "lua55", "getlocal_tail_repro": "lua52",
    "ipairs_stop_repro": "lua53",
}
AUX_VERDICTS = {
    "env_default": "DESVIO_FORA_DO_ESCOPO", "random0_bits_repro": I,
    "random0_interface_repro": D, "close_jit_loop_repro": I,
    "coroclose_running_repro": D, "close_yield_repro": D, "pack_small_repro": D,
    "utf8_offset_arity_repro": D, "io_read_zero_eof_repro": C, "io_star_l_repro": C,
    "table_create_name_repro": "DESVIO_FORA_DO_ESCOPO_FUNCIONAL",
    "global_duplicate_repro": D, "getlocal_tail_repro": D, "ipairs_stop_repro": D,
}
AUX_NOTES = {
    "env_default": "sem modo/E; é o desvio declarado de _ENV fora do contrato óptico tE, não uma falha desse contrato",
    "random0_bits_repro": "odd/big e sequências de PRNG não são oráculo semântico de precisão; apenas registram a execução",
    "random0_interface_repro": "fork e 5.4 aceitam random(0); 5.2/5.3 rejeitam com interval is empty",
    "close_jit_loop_repro": "não reproduziu o defeito histórico neste caso x86-64; não fecha DEBT-053 nem prova toda a cobertura JIT",
    "coroclose_running_repro": "__close vê coroutine.running()==co=true na 5.4.9 e false no fork",
    "close_yield_repro": "fork: yield across C boundary/dead; Lua 5.4.9: yield permitido/suspended",
    "pack_small_repro": "o caminho literal→pack difere em 2^53+1; não isola lexer de pack e não implica endian",
    "utf8_offset_arity_repro": "somente a referência 5.5.1 devolve dois índices; fork/5.3/5.4 devolvem um",
    "io_read_zero_eof_repro": "zero-length, leituras parciais e EOF coincidem nos seis",
    "io_star_l_repro": "somente *L; L sem asterisco é testado separadamente",
    "table_create_name_repro": "texto do erro é ? no fork contra create na 5.5.1; DEBT-052, fora do comportamento funcional",
    "global_duplicate_repro": "duplicado é erro de compilação no fork contra erro em execução na 5.5.1",
    "getlocal_tail_repro": "tail call com parâmetros fixos dá nil no fork contra (*vararg) na referência",
    "ipairs_stop_repro": "no término, fork devolve zero resultados; Lua 5.3/5.4 devolve um nil",
}
AUXILIARY = []
for name in DATA["targeted"]["cases"]:
    case = DATA["targeted"]["cases"][name]
    AUXILIARY.append({
        "id": name, "verdict": AUX_VERDICTS[name], "oracle": ORACLE[name],
        "evidence": [f"targeted:{name}"], "note": AUX_NOTES[name],
        "source": case["source"],
    })

# Matrix identity is recorded, never rewritten.
matrix_blob = subprocess.check_output(["git", "hash-object", "docs/compat/matrix.md"], cwd=ROOT, text=True).strip()
matrix_sha = hashlib.sha256(MATRIX_PATH.read_bytes()).hexdigest()
# The evidence snapshot keeps the HEAD on which its CI/results were obtained.
# Publishing the audit in a later commit must not rewrite that historical fact.
current_head = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
head = DATA.get("ci", {}).get("head") or current_head
assert matrix_blob == "a4c22988a8e7a6d5bb31c9025d614a62fb00c0ab"
assert not subprocess.check_output(["git", "diff", "--name-only", "HEAD", "--", "docs/compat/matrix.md"], cwd=ROOT, text=True).strip()

TRIAGE = {
    "schema_version": 1,
    "head": head,
    "base": "b82d612fe6d4d9901e63cb9fb9d7ddd201b03180",
    "matrix": {"path": "docs/compat/matrix.md", "git_blob": matrix_blob, "sha256": matrix_sha, "edited": False},
    "evidence_file": "docs/audit/divergence-results.json",
    "official_sources": DATA.get("official_sources", {"sources": []}),
    "reference_by_version": REF,
    "criteria": {
        C: "comportamento diretamente testado no x86-64 atual para o escopo declarado; não é OK integral da versão nem validação PPC",
        D: "diferença comportamental relevante ou desvio declarado no escopo; testes básicos podem passar, mas não se promove OK integral",
        I: "presença, amostra, oráculo indisponível ou configuração insuficiente; não promove OK",
    },
    "axis_semantics": {
        "behavior": "teste direto, amostra, presença ou evidência parcial; independente do veredito",
        "difference": "comparação textual da sonda principal e sondas dirigidas; IGUAL não é OK integral",
        "coverage": "suficiência para o escopo revisado; pode ser insuficiente mesmo com DESVIO",
        "declared_deviation": "desvio explicitamente fixado/documentado, com escopo quando fora do contrato",
    },
    "counts": {"total": 65, **dict(COUNTS)},
    "coverage_counts": dict(COVERAGE_COUNTS),
    "by_version": {k: dict(v) for k, v in BY_VERSION.items()},
    "excluded": {"ABSENT": 20, "legacy_5_1": 4},
    "rows": ROWS,
    "differential": {"lua_ids": 66, "identical": 53, "different": 13, "different_ids": sorted(DIFF_IDS), "review": REVIEW},
    "auxiliary": AUXILIARY,
}
OUT_JSON.write_text(json.dumps(TRIAGE, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
DATA["matrix_triage"] = {"artifact": "docs/audit/matrix-triage.json", "rows": 65, "counts": TRIAGE["counts"], "coverage_counts": TRIAGE["coverage_counts"]}
RAW_PATH.write_text(json.dumps(DATA, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def md(value: object) -> str:
    return str(value).replace("|", "\\|").replace("\n", " ").strip()


def code(value: object) -> str:
    return "<code>" + html.escape(str(value), quote=False).replace("|", "&#124;").replace("\n", "<br>") + "</code>"


def short_evidence(items: list[str]) -> str:
    return ", ".join(f"`{x}`" for x in items)


def behavior_cell(r: dict) -> str:
    return f"**{r['behavior']['status']}**; {md(short_evidence(r['behavior']['evidence']))}"


def difference_cell(r: dict) -> str:
    return f"**{r['difference']['status']}**; {md(r['difference']['detail'])}"


def coverage_cell(r: dict) -> str:
    return f"**{r['coverage']['status']}**; {md(r['coverage']['note'])}"


def pin_cell(r: dict) -> str:
    p = r["declared_deviation"]
    if p["status"] == "nenhum":
        return "nenhum"
    return f"**{p['status']}**; {md(short_evidence(p['evidence']))}; {md(p['note'])}"


RECHECK = "ADR-065 documenta a revisão RISC-V e as decisões pendentes 051, 065 e 066. DEBT-002 continua sem prova de saída compilada com fecháveis ativos (contracts.md). Revalidação e4f68f0b: UTF-8 com NUL, 53 de 66 saídas iguais. ADR-064 registra os 20 desvios. Sondas adicionais em coverage_recheck e docs/audit/contracts.md. A matriz é atual e as execuções originais mantêm suas revisões. Revisão de 16fdef06 integrada em f3d3182a (Linux x86-64). LUA52-FMT-Q-INF e LUA52-IO-READ-L corrigidos conforme Lua 5.2.4. As cinco sondas LUA52 da revisão e fmtq foram repetidas. Valores anteriores em lua52_recheck. A suíte histórica e a CI abaixo continuam vinculadas ao HEAD original. A revisão do PR 9 em b0210275 está separada em contracts_pr9 e docs/audit/contracts.md."

# Main triage Markdown.
lines = [
    "# Triagem da matriz de compatibilidade — auditoria dirigida", "",
    RECHECK, "",
    "Referências por nome: Lua 5.2.4 (`lua52`), 5.3.6 (`lua53`), 5.4.9 (`lua54-9`) e 5.5.1 (`lua55`); 5.4.8 permanece no JSON como segunda referência 5.4.", "",
    "## Como ler os quatro eixos", "",
    f"- **Comportamento**: `{C}` significa comportamento diretamente testado no x86-64 atual para o escopo declarado; não significa conformidade integral da versão nem validação PPC.",
    f"- **Diferença observada**: `{D}` registra diferença comportamental relevante ou desvio no escopo; a coluna `diferença` também mostra quando a sonda principal foi idêntica.",
    f"- **Cobertura**: `{I}` significa presença, amostra, oráculo indisponível ou configuração insuficiente. Ela é independente do veredito: uma linha pode ser `DESVIO` e ter cobertura insuficiente ao mesmo tempo.",
    "- **Desvio fixado**: identifica `BEHAVIOUR-PIN`, `declared deviation` ou diferença documentada. Desvios fora do escopo óptico/funcional são marcados explicitamente.", "",
    "As 20 linhas `ABSENT` e as quatro linhas legadas 5.1 estão fora desta triagem. A coluna `matriz` preserva o status versionado; o veredito é da auditoria e não altera a matriz.", "",
    "## Resumo", "", "| versão | linhas | confirmado | desvio | cobertura insuficiente (veredito) |", "|---|---:|---:|---:|---:|",
]
for version in ("LUA52", "LUA53", "LUA54", "LUA55"):
    c = BY_VERSION[version]
    lines.append(f"| {version} | {sum(c.values())} | {c[C]} | {c[D]} | {c[I]} |")
lines.append(f"| **total** | **65** | **{COUNTS[C]}** | **{COUNTS[D]}** | **{COUNTS[I]}** |")
lines += ["", f"Cobertura independente: **{COVERAGE_COUNTS['suficiente_para_o_escopo']} suficiente para o escopo**, **{COVERAGE_COUNTS['insuficiente']} insuficiente**.", "",
          "## Linhas versionadas `OK`/`PARTIAL` (65)", "",
          "| ID | matriz | comportamento/testes | diferença observada | cobertura | desvio fixado | veredito | escopo |",
          "|---|---|---|---|---|---|---|---|"]
for r in ROWS:
    lines.append(f"| `{r['id']}` | {r['matrix_status']} | {behavior_cell(r)} | {difference_cell(r)} | {coverage_cell(r)} | {pin_cell(r)} | **{r['verdict']}** | {md(r['scope'])} |")
lines += ["", "## Revisão das 13 diferenças textuais", "",
          "A comparação é feita pelo nome do cenário e pela referência da mesma versão. `IGUAL` na tabela differential não é sinônimo de OK; cada diferença recebe uma leitura semântica.", "",
          "| ID | veredito | leitura | evidências |", "|---|---|---|---|"]
for r in REVIEW:
    lines.append(f"| `{r['id']}` | **{r['verdict']}** | {md(r['rationale'])} | {md(short_evidence(r['evidence']))} |")
lines += ["", "## Sondas dirigidas com fonte salva", "",
          "As entradas estão em `targeted.cases` no JSON cru, com `source` e stdout/stderr/returncode por runtime. A invocação é `[executable, \"-e\", source]` em processo novo, `LC_ALL=C`, timeout de 15 s. Runtimes sem a sintaxe são omitidos, não tratados como divergência.", "",
          "| sonda | oráculo | leitura | observação | fonte |", "|---|---|---|---|---|"]
for a in AUXILIARY:
    lines.append(f"| `{a['id']}` | `{a['oracle']}` | **{a['verdict']}** | {md(a['note'])} | `targeted:{a['id']}` (source no JSON) |")
lines += ["", "## Cobertura atual", "",
          f"A suíte completa do HEAD auditado `{head}` rodou com `src/luajit test/run.lua`: **866 tests, 856 passed, 0 failed, 10 skipped (on+off)**, `rc=0`, stderr vazio.", "",
          "Os 50 arquivos de `test/cases` também foram executados em processos separados; os resumos estão em `docs/audit/divergence-results.json` (`suite_files.records`). Os números do harness são execuções on+off, não contagens de casos lógicos.", "",
          "Esses resultados não eliminam os desvios acima: vários testes fixam deliberadamente desvios em vez de afirmar conformidade com a referência. A revalidação PPC está em `pending.md`.", "",
          "## Artefatos", "",
          "- `docs/audit/matrix-triage.json`: 65 linhas legíveis por máquina, quatro eixos, contagens e revisão differential.",
          "- `docs/audit/divergence-table.md`: 103 cenários × seis interpretadores, com saídas brutas.",
          "- `docs/audit/pending.md`: desvios, cobertura ausente, proveniência e validação externa.",
          "- `docs/audit/divergence-results.json`: evidência crua isolada, API C, suíte, CI e sondas dirigidas.",
          "- `test/tools/audit/validate_reports.py`: validação semântica somente leitura dos artefatos.", ""]
(ROOT / "docs/audit/compat-matrix-triage.md").write_text("\n".join(lines), encoding="utf-8")

# Differential table.  Outputs are taken from the raw isolated records, not from
# the semantic triage, so this view remains useful for reproducing comparisons.
def output_for(scenario: str, runtime: str) -> str:
    value = DATA["results"][scenario][runtime]["stdout"].strip()
    prefix = scenario + "="
    return value[len(prefix):] if value.startswith(prefix) else value

lines = [
    "# Saídas diferenciais isoladas", "",
    RECHECK, "",
    "**103 cenários × 6 interpretadores = 618 processos; todos rc=0 e stderr vazio.**", "",
    "Para IDs `LUA52`–`LUA55`, a comparação usa a referência da mesma versão; para sondas auxiliares a coluna indica apenas se as seis saídas são idênticas. `IGUAL` é textual, não um veredito de conformidade.", "",
    "| cenário | fork | lua52 | lua53 | lua54-8 | lua54-9 | lua55 | comparação |", "|---|---|---|---|---|---|---|---|",
]
for scenario in DATA["scenarios"]:
    values = [output_for(scenario, rt) for rt in DATA["runtimes"]]
    if scenario.startswith("LUA"):
        relation = "IGUAL" if scenario in SAME_IDS else "DIFERE"
    else:
        relation = "IGUAL nas 6" if len(set(values)) == 1 else "auxiliar: difere"
    lines.append("| " + " | ".join([f"`{scenario}`"] + [code(v) for v in values] + [relation]) + " |")
lines += ["", f"Comparação por nome na referência da versão: **{len(SAME_IDS)} iguais, {len(DIFF_IDS)} diferentes** entre {len(LUA_IDS)} IDs LUA.", "",
          "Os 13 diferentes são revisados semanticamente em `compat-matrix-triage.md` e `matrix-triage.json`; nenhum placar histórico foi reutilizado.", "",
          "## Sondas de C-API", "", "| sonda | resultado |", "|---|---|",
          "| `lua_copy` | saída idêntica em top/middle/nil; amostra inicial de três casos, ampliada com test/tools/audit/api_copy.c em contracts_pr9. |",
          "| `lua_resetthread` | saída bruta difere no diagnóstico do caso 3 e no caso 6 exclusivo do fork; após normalização limitada, casos comuns são idênticos. Veredito: DESVIO. |", "",
          "## Sondas dirigidas canônicas", "",
          "Cada linha usa o oráculo indicado; o fonte completo está em `targeted.cases.<nome>.source` no JSON.", "",
          "| caso | fork | referência | leitura |", "|---|---|---|---|"]
for a in AUXILIARY:
    name = a["id"]
    records = DATA["targeted"]["cases"][name]["runtimes"]
    fork = clean_output(records.get("fork", {}).get("stdout", ""), 180) or "—"
    ref = clean_output(records.get(a["oracle"], {}).get("stdout", ""), 180) or "—"
    lines.append(f"| `{name}` | {code(fork)} | `{a['oracle']}`: {code(ref)} | {md(a['note'])} |")
(ROOT / "docs/audit/divergence-table.md").write_text("\n".join(lines) + "\n", encoding="utf-8")

# Pending report: list deviations and missing coverage independently, then the
# external/provenance gates that remain outside the local x86-64 evidence.
try:
    manifest_count = len(json.loads((ROOT / "docs/audit/divergence-manifest.json").read_text(encoding="utf-8"))["entries"])
    manifest_note = f"o manifesto atual tem {manifest_count} entradas; o verificador retorna OK"
except (OSError, KeyError, json.JSONDecodeError):
    manifest_note = "o manifesto deve ser regenerado com tools/docs/divergence_manifest.py antes da verificação"
lines = [
    "# Pendências da auditoria de divergências e frescor", "",
    RECHECK, "",
    "## Revisão do PR 9", "",
    "Ver `docs/audit/contracts.md` para as doze sondas, quatro decisões de compatibilidade e o desenho do DEBT-002. O PPC do job 163568421885 reproduziu os 15 nomes conhecidos. Veja a revalidação abaixo.", "",
    "## Desvios que exigem decisão ou documentação", "",
    "| ID | comportamento | diferença | desvio fixado |","|---|---|---|---|",
]
for r in ROWS:
    if r["verdict"] == D:
        pin = r["declared_deviation"]
        pin_text = "não declarado" if pin["status"] == "nenhum" else f"{pin['status']}: {pin['note']}"
        lines.append(f"| `{r['id']}` | {md(r['behavior']['status'])} | {md(r['difference']['detail'])} | {md(pin_text)} |")
lines += ["", "## Cobertura das três lacunas", "", "Sondas em test/tools/audit/remaining.lua e test/tools/refprobe/resetthread.c. Intervalos e random(0), transições declaradas do GC e dois resets com reutilização foram exercitados. Os três desvios permanecem. A cobertura não mede a distribuição nem implementa coleta geracional. Ver ADR-064."]
for r in ROWS:
    if r["coverage"]["status"] == "insuficiente":
        lines.append(f"| `{r['id']}` | {r['verdict']} | {md(r['coverage']['note'])} |")
lines += ["", "## Diferenças fora do escopo principal", "",
          "- `LUA52-ENV`: o modo óptico `tE` tem testes dedicados em `52_base.lua`; a sonda `local _ENV` sem `E` (`targeted:env_default`) é o desvio declarado de DEBT-032 e não é usada como falha desse contrato óptico.",
          "- `LUA55-TABLE-CREATE`: o comportamento funcional tem testes dedicados; o texto `'?'` contra `'create'` é DEBT-052 e fica separado do contrato funcional.",
          "- `LUA54-RANDOM-INT`: `random(0)` não é `random(m,n)`; a sonda de interface é registrada separadamente e a distribuição de PRNG não é usada como prova de bits.",
          "- `LUA53-UTF8`: a aridade de `utf8.offset` da 5.5 não reescreve a linha 5.3; a diferença fica em `LUA55-UTF8-OFFSET` e na sonda dirigida.", "",
          "## Validação externa atual", "",
          f"- CI `52819446469` e multiarch `52819446787`: API e página pública marcam `success` para o HEAD auditado `{head}`. Isso valida o HEAD versionado na evidência, não os artefatos de auditoria nem um commit de publicação posterior.",
          "- **PPC histórico**: run `52819446787`, job `163501144519`; a API mostra job/passos `success`, mas as anotações públicas mostram `Process completed with exit code 1`, `851 tests, 826 passed, 15 failed, 10 skipped`, guest Illegal instruction e `pending and unresolved`. Os 15 nomes estão no JSON `ci.ppc.failed_cases`.",
          "- Download de `ppc-logs` (artifact `18268817748`) e endpoint de logs falharam com `EOF`; a evidência usada é a página pública do job, não uma afirmação de logs integralmente inspecionados.",
          "- PR 9, Linux x86-64 com LUAJIT_ENABLE_LUA55COMPAT: 892 testes, 880 aprovados, 12 ignorados. O passo extra antes ignorado agora tem uma sonda própria. Contagem local histórica.", "",
          "### Revalidação PPC32 em 9eddf7d9", "",
          "Job 163600717848 → jobs 163699993797 e 163705131456 após c1682bd4. Das 15 falhas, 14 desapareceram. O SIGILL em sin(0) também ocorre em C puro. Com o mesmo ELF e sysroot e apenas o QEMU atualizado de 7.2 para 10.0.13, a suíte local terminou com 892/882/0/10. Detalhes em contracts.md.", "",
          f"CI PPC após a troca (job {DATA['ppc_recheck']['ci_after']['job']}): `{DATA['ppc_recheck']['ci_after']['probe']}`, `{DATA['ppc_recheck']['ci_after']['summary']}`.", "",
          "| Falha de origem | Após IDIV | QEMU 10 local |", "|---|---|---|"]
for name in DATA["ppc_recheck"]["before"]:
    status = "SIGILL" if name in DATA["ppc_recheck"]["after_idiv"] else "ausente"
    result = "22 casos aprovados" if status == "SIGILL" else "aprovado"
    lines.append(f"| `{md(name)}` | {status} | {result} |")
lines += ["",
          "## Fontes oficiais 5.2.4", ""]
for source in DATA.get("official_sources", {}).get("sources", []):
    lines.append(f"- `{source['path']}`:{source['lines']} — {source['fact']} SHA-256 `{source['sha256']}`.")
lines += ["", "## Proveniência e manifesto", "",
          f"- Gerador e verificador foram exercitados; {manifest_note}.",
          "- No momento da geração, `HEAD` simbólico era permitido somente para arquivos novos do worktree; após o commit, o manifesto é regenerado com hashes reais. Teste negativo confirma rejeição para `src/lib_utf8.c`, que já está no diff de HEAD.",
          "- `src/lib_utf8.c` e `src/lib_strpack.c`: porte da Lua 5.4.9, como registrado anteriormente.",
          "- RISC-V inicial: o commit `175094318bacc02a8e3304438cc9b35140e9b04b` (`riscv(interp): add base assembly interpreter VM`) é idêntico por SHA no fork, em `plctlab/LuaJIT` e em `unkgns/LuaJIT`; autor `gns` (`wangbingzhen.riscv@isrc.iscas.ac.cn`), 2026-08-11. O histórico inclui também `8a44b36e` (macros) e `39836423` (hooks). Proveniência do porte inicial rastreada; não se extrapola a identidade do commit para modificações posteriores.",
          "- `src/lj_arch.h`: histórico rastreável à distribuição oficial `LuaJIT/LuaJIT`; commit compartilhado por SHA `7ff85518540617c0f97c4720558bb21c245994a8` (Mike Pall, 2026-06-24, colisão de macro iOS). O histórico do caminho remonta pelo menos à versão beta1 de 2009 (`55b16959`). Isso comprova a proveniência do arquivo do upstream, não a autoria individual de cada linha modificada pelo fork.",
          "",
          "## Comandos de validação", "",
          "- `PYTHONDONTWRITEBYTECODE=1 python3 -B test/tools/audit/render_reports.py`",
          "- `PYTHONDONTWRITEBYTECODE=1 python3 -B test/tools/audit/validate_reports.py`",
          "- `PYTHONDONTWRITEBYTECODE=1 python3 -B tools/docs/divergence_manifest.py`",
          "- `PYTHONDONTWRITEBYTECODE=1 python3 -B tools/docs/divergence.py`",
          "- `make docscheck`",
          "- `make -s compat` (hash da matriz versionada verificado antes/depois)",
          "- Suíte local completa e 50 processos por arquivo: resultados no JSON.", ""]
(ROOT / "docs/audit/pending.md").write_text("\n".join(lines), encoding="utf-8")

print("wrote matrix-triage.json and three Markdown reports")
print("verdicts", dict(COUNTS), "coverage", dict(COVERAGE_COUNTS))
print("differential", len(SAME_IDS), len(DIFF_IDS), "scenarios", len(DATA["scenarios"]), "matrix", matrix_blob)
