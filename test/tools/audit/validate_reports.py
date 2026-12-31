#!/usr/bin/env python3
"""Read-only semantic validation of the compatibility audit artifacts."""
from __future__ import annotations

import hashlib
import json
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RAW = ROOT / "docs/audit/divergence-results.json"
TRIAGE = ROOT / "docs/audit/matrix-triage.json"
MATRIX = ROOT / "docs/compat/matrix.md"
REPORTS = [
    ROOT / "docs/audit/compat-matrix-triage.md",
    ROOT / "docs/audit/divergence-table.md",
    ROOT / "docs/audit/pending.md",
]
DATA = json.loads(RAW.read_text(encoding="utf-8"))
T = json.loads(TRIAGE.read_text(encoding="utf-8"))
ERRORS: list[str] = []


def check(condition: bool, message: str) -> None:
    if not condition:
        ERRORS.append(message)


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


# Matrix and selected-row identity.
all_rows = []
selected = []
for line in MATRIX.read_text(encoding="utf-8").splitlines():
    m = re.match(r"\|\s*(OK|PARTIAL|ABSENT)\s*\|\s*`([^`]+)`\s*\|\s*([^|]+)\|", line)
    if not m:
        continue
    item = (m.group(1), m.group(2))
    all_rows.append(item)
    if m.group(1) in ("OK", "PARTIAL") and m.group(2).startswith("LUA5"):
        selected.append(item)
check(len(all_rows) == 89, f"matrix rows={len(all_rows)}, expected 89")
check(Counter(s for s, _ in all_rows) == {"OK": 63, "PARTIAL": 6, "ABSENT": 20}, "matrix status counts differ")
check(len(selected) == 65, f"selected rows={len(selected)}, expected 65")
check(Counter(s for s, _ in selected) == {"OK": 59, "PARTIAL": 6}, "selected OK/PARTIAL counts differ")
rows = T.get("rows", [])
check(len(rows) == 65, f"triage rows={len(rows)}, expected 65")
check({r["id"] for r in rows} == {i for _, i in selected}, "triage IDs differ from matrix")
status_by_id = dict((i, s) for s, i in selected)
for r in rows:
    check(r.get("matrix_status") == status_by_id.get(r.get("id")), f"matrix status mismatch: {r.get('id')}")
    for key in ("behavior", "difference", "coverage", "declared_deviation", "verdict", "scope"):
        check(key in r, f"missing {key}: {r.get('id')}")
check(Counter(r["verdict"] for r in rows) == Counter({k: v for k, v in T["counts"].items() if k != "total"}), "verdict counts differ")
check(Counter(r["coverage"]["status"] for r in rows) == Counter(T["coverage_counts"]), "coverage counts differ")
check(T["matrix"]["git_blob"] == git("hash-object", "docs/compat/matrix.md"), "matrix blob mismatch")
check(T["matrix"]["sha256"] == hashlib.sha256(MATRIX.read_bytes()).hexdigest(), "matrix sha256 mismatch")
check(T["matrix"]["edited"] is False, "matrix marked edited")
check(not git("diff", "--name-only", "HEAD", "--", "docs/compat/matrix.md"), "matrix has a tracked diff")
check(T["head"] == DATA["ci"]["head"], "triage/raw CI HEAD mismatch")
check(
    subprocess.run(
        ["git", "merge-base", "--is-ancestor", T["head"], "HEAD"],
        cwd=ROOT, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        check=False,
    ).returncode == 0,
    "triage HEAD is not an ancestor of the current HEAD",
)
check(T.get("official_sources") == DATA.get("official_sources"), "official-source metadata differs between triage and raw JSON")

# Raw isolated execution and canonical directed probes.
check(len(DATA["scenarios"]) == 103, "base scenario count differs")
check(len(DATA["results"]) == 103, "base result count differs")
check(sum(len(v) for v in DATA["results"].values()) == 618, "base execution count differs")
for scenario, by_runtime in DATA["results"].items():
    check(set(by_runtime) == set(DATA["runtimes"]), f"runtime set mismatch: {scenario}")
    for runtime, record in by_runtime.items():
        check(record.get("returncode") == 0, f"nonzero base execution: {scenario}/{runtime}")
        check(record.get("timed_out") is False, f"timeout: {scenario}/{runtime}")
        check(record.get("stderr") == "", f"stderr: {scenario}/{runtime}")
check("targeted_repro" not in DATA, "stale targeted_repro section remains")
check(isinstance(DATA.get("targeted", {}).get("cases"), dict), "canonical targeted section missing")
for name, case in DATA.get("targeted", {}).get("cases", {}).items():
    check(isinstance(case.get("source"), str) and bool(case["source"].strip()), f"missing targeted source: {name}")
    check(bool(case.get("runtimes")), f"missing targeted runtimes: {name}")
    for runtime, record in case.get("runtimes", {}).items():
        check(runtime in DATA["runtimes"], f"unknown targeted runtime: {name}/{runtime}")
        check("returncode" in record and "stdout" in record and "stderr" in record, f"incomplete targeted record: {name}/{runtime}")

# Differential comparison is recomputed, not copied from a report.
ref = {"LUA52": "lua52", "LUA53": "lua53", "LUA54": "lua54-9", "LUA55": "lua55"}
lua_ids = [s for s in DATA["scenarios"] if s.startswith("LUA")]
different = [s for s in lua_ids if DATA["results"][s]["fork"]["stdout"] != DATA["results"][s][ref[s[:5]]]["stdout"]]
check(len(lua_ids) == 66, f"LUA differential IDs={len(lua_ids)}, expected 66")
check(len(different) == 13, f"different IDs={len(different)}, expected 13")
check(len(lua_ids) - len(different) == 53, "identical count differs")
check(set(T["differential"]["different_ids"]) == set(different), "triage differential IDs differ")
check(len(T["differential"]["review"]) == 13, "differential review count differs")
check({r["id"] for r in T["differential"]["review"]} == set(different), "differential review IDs differ")

cov = DATA["coverage_recheck"]
check(cov["lua53"] == "random\t-7\tfalse\tfalse\tfalse\t-\n", "Lua 5.3 random")
for runtime, mode in [("fork", "incremental"), ("lua54", "generational")]:
    check(cov[runtime] == "random\t-7\tfalse\tfalse\ttrue\tnumber\n" +
          f"gc\tincremental\t{mode}\t{mode}\tincremental\tfalse\n", runtime + " GC/random")
    check(cov["reset_"+runtime].endswith("case7 resets=0,0 resume=0 order=ba\n"), runtime + " reset")
check(DATA["results"]["utf8_nul"]["fork"]["stdout"] == "utf8_nul=n(3),n(3)\n", "UTF-8 NUL")
check(T["coverage_counts"].get("insuficiente", 0) == 0, "remaining coverage gaps")
contracts = DATA["contracts_pr9"]
check(len(contracts) == 12, "expected twelve PR 9 contracts")
by_id = {r["id"]: r for r in rows}
for key, case in contracts.items():
    scope = DATA["ppc_recheck"]["scope"] if key == "LUA53-IDIV-CDATA" else case["scope"]
    check(by_id[key]["scope"] == scope, f"contract scope differs: {key}")
    outcome = "igual" if case["fork"] == case["reference"] else "diferente"
    check(by_id[key]["difference"]["status"].endswith("contrato_" + outcome),
          f"wrong comparison: {key}")
    expected = "DESVIO" if outcome == "diferente" else "COMPORTAMENTO_CONFIRMADO"
    check(by_id[key]["verdict"] == expected, f"wrong verdict: {key}")
loop = contracts["LUA54-FOR-READONLY"]
check(loop["flag"] == loop["lua55"] == "false,false,true,true", "wrong loop flag result")
check(loop["fork"] == loop["reference"] == "true,true,true,true", "wrong Lua 5.4 result")

# Every evidence reference must resolve to a real path or raw section.
def evidence_refs(value):
    if isinstance(value, dict):
        for key, item in value.items():
            if key == "evidence" and isinstance(item, list):
                for ref_value in item:
                    if isinstance(ref_value, str):
                        yield ref_value
            else:
                yield from evidence_refs(item)
    elif isinstance(value, list):
        for item in value:
            yield from evidence_refs(item)


def check_ref(ref_value: str) -> None:
    if ref_value.startswith("isolated:"):
        check(ref_value.split(":", 1)[1] in DATA["results"], f"unknown isolated ref: {ref_value}")
    elif ref_value.startswith("targeted:"):
        check(ref_value.split(":", 1)[1] in DATA["targeted"]["cases"], f"unknown targeted ref: {ref_value}")
    elif ref_value.startswith("c_api:"):
        check(ref_value.split(":", 1)[1] in DATA["c_api"], f"unknown C API ref: {ref_value}")
    elif ref_value.startswith("ci:"):
        check(ref_value.split(":", 1)[1] in DATA["ci"], f"unknown CI ref: {ref_value}")
    elif ref_value.startswith(("test/", "docs/", "tools/", "src/")):
        check((ROOT / ref_value).exists(), f"missing evidence path: {ref_value}")


for ref_value in evidence_refs(T):
    check_ref(ref_value)
for row in rows:
    scenario = row["id"]
    if scenario in DATA["results"]:
        expected_ref = ref[scenario[:5]]
        check(row["difference"].get("reference") == expected_ref, f"wrong reference: {scenario}")
        check(row["difference"].get("fork_stdout") == DATA["results"][scenario]["fork"]["stdout"], f"fork stdout mismatch: {scenario}")
        check(row["difference"].get("reference_stdout") == DATA["results"][scenario][expected_ref]["stdout"], f"reference stdout mismatch: {scenario}")

# Suite and CI annotations are evidence, not substitutes for semantic review.
check(len(DATA["suite_files"]["records"]) == 50, "per-file suite count differs")
for path, record in DATA["suite_files"]["records"].items():
    check((ROOT / path).is_file(), f"suite path missing: {path}")
    check(record.get("returncode") == 0, f"suite file failed: {path}")
    check(record.get("timed_out") is False, f"suite file timeout: {path}")
    check(record.get("stderr") == "", f"suite file stderr: {path}")
check(DATA["full_suite"]["summary"] == ["866 tests, 856 passed, 0 failed, 10 skipped (on+off)"], "full suite summary differs")
check(DATA["ci"]["head"] == T["head"], "CI HEAD mismatch")
check(len(DATA["ci"]["ppc"]["failed_cases"]) == 15, "PPC failed-case count differs")
review = DATA["ppc_recheck"]
check(len(set(review["before"])) == 15, "PPC baseline names differ")
check(review["after_idiv"] == ["cases/regression/05_stdlib.lua: the case file did not finish"], "PPC residual differs")
after = review["same_binary_qemu10"]
check(after["stdlib_passed"] == 22 and not after["failed_cases"] and
      after["summary"] == "892 tests, 882 passed, 0 failed, 10 skipped (on+off)", "PPC retest differs")
check(review["ci_after"]["summary"] == after["summary"] and review["ci_after"]["probe"] == "sin(0) = 0x0p+0", "PPC CI differs")
for source in DATA.get("official_sources", {}).get("sources", []):
    path = Path(source["path"])
    check(path.is_file(), f"official source missing: {path}")
    if path.is_file():
        check(hashlib.sha256(path.read_bytes()).hexdigest() == source["sha256"], f"official source hash differs: {path}")
    check(bool(source.get("lines")) and bool(source.get("fact")), f"incomplete official source metadata: {path}")

# Markdown structure and references.
texts = {p: p.read_text(encoding="utf-8") for p in REPORTS}
for path, text in texts.items():
    check(bool(text.strip()), f"empty report: {path}")
    for bad in ("não_revisado", "TODO", "targeted_repro", "princip l", "d comport", "faixas_"):
        check(bad not in text, f"stale/typo marker {bad!r} in {path.name}")
    # Each contiguous Markdown table must have a stable number of columns.
    block: list[str] = []
    def check_block(lines: list[str], name: str) -> None:
        if not lines:
            return
        counts = [len(re.findall(r"(?<!\\)\|", line)) for line in lines]
        check(len(set(counts)) == 1, f"inconsistent table columns in {name}: {counts}")
    for line in text.splitlines() + [""]:
        if line.startswith("|"):
            block.append(line)
        else:
            check_block(block, path.name)
            block = []
    # Paths in backticks that look like repository paths must exist.  Commands
    # with arguments and schema notation are intentionally not treated as paths.
    for value in re.findall(r"`([^`]+)`", text):
        if " " in value or value.startswith(("targeted.", "isolated:", "c_api:", "ci:")):
            continue
        if value.startswith(("test/", "docs/", "tools/", "src/")):
            check((ROOT / value).exists(), f"missing Markdown path {value} in {path.name}")

main = texts[REPORTS[0]]
for _, row_id in selected:
    check(f"`{row_id}`" in main, f"missing matrix ID in main report: {row_id}")
for scenario in different:
    check(f"`{scenario}`" in main, f"missing differential ID in main report: {scenario}")
for name in DATA["targeted"]["cases"]:
    check(f"`{name}`" in main, f"missing directed probe in main report: {name}")
    check(f"`{name}`" in texts[REPORTS[1]], f"missing directed probe in differential report: {name}")
check("targeted:LUA" not in main and "targeted.LUA" not in main, "base scenario referenced as targeted")

if ERRORS:
    for error in ERRORS:
        print("ERRO:", error, file=sys.stderr)
    print(f"validação semântica dos relatórios: FALHOU; erros={len(ERRORS)}", file=sys.stderr)
    raise SystemExit(1)
print("validação semântica dos relatórios: OK; matriz=89 (63/6/20), triagem=65, diferenças=13, base=103x6, sondas dirigidas=", len(DATA["targeted"]["cases"]))
