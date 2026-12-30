#!/usr/bin/env python3
"""Run each audit probe in a fresh OS process, then save the raw evidence.

This is deliberately an audit tool, not part of the LuaJIT runtime or its
compatibility matrix.  It never reuses the aggregate probe output: every
scenario/runtime pair is a new interpreter invocation and has its own timeout.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import json
import os
import re
import subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
PROBE = ROOT / "test/tools/audit/freshness_probe.lua"
DEFAULT_OUTPUT = ROOT / "docs/audit/divergence-results.json"
RUNTIMES = {
    "fork": ROOT / "src/luajit",
    "lua52": Path("/tmp/lua-official/lua-5.2.4/lua-manual"),
    "lua53": Path("/tmp/lua-official/lua-5.3.6/lua-manual"),
    "lua54-8": Path("/tmp/lua-official/lua-5.4.8/lua-manual"),
    "lua54-9": Path("/tmp/lua-official/lua-5.4.9/lua-manual"),
    "lua55": Path("/tmp/lua-official/lua-5.5.1/lua-manual"),
}


def scenario_names() -> list[str]:
    """Read the two probe tables without executing the aggregate probe."""
    text = PROBE.read_text(encoding="utf-8")
    base = text.split("local probes = {", 1)[1].split("\n}\n\nlocal matrix_probes", 1)[0]
    matrix = text.split("local matrix_probes = {", 1)[1].split("\n}\n\nfor name, probe", 1)[0]
    names = re.findall(r"^  ([A-Za-z_][A-Za-z0-9_]*)\s*=\s*function", base, re.M)
    names += re.findall(r"\[\"([^\"]+)\"\]\s*=", matrix)
    return sorted(set(names))


def version(exe: Path) -> dict[str, str]:
    try:
        p = subprocess.run([str(exe), "-v"], cwd=ROOT, text=True,
                           stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                           timeout=10, check=False)
        return {"returncode": str(p.returncode), "stdout": p.stdout,
                "stderr": p.stderr}
    except (OSError, subprocess.TimeoutExpired) as exc:
        return {"error": str(exc)}


def run_one(exe: Path, scenario: str) -> dict[str, object]:
    env = os.environ.copy()
    env.update({"LC_ALL": "C", "LANG": "C", "PYTHONDONTWRITEBYTECODE": "1"})
    try:
        p = subprocess.run(
            [str(exe), str(PROBE.relative_to(ROOT)), scenario], cwd=ROOT,
            env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            timeout=30, check=False,
        )
        return {"returncode": p.returncode, "stdout": p.stdout, "stderr": p.stderr,
                "timed_out": False}
    except subprocess.TimeoutExpired as exc:
        return {"returncode": None, "stdout": exc.stdout or "",
                "stderr": exc.stderr or "", "timed_out": True}
    except OSError as exc:
        return {"returncode": None, "stdout": "", "stderr": str(exc),
                "timed_out": False}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--scenario", action="append", dest="scenarios")
    args = parser.parse_args()
    names = args.scenarios or scenario_names()
    missing = [str(exe) for exe in RUNTIMES.values() if not exe.is_file()]
    if missing:
        parser.error("missing runtime binaries: " + ", ".join(missing))
    jobs = [(runtime, scenario) for scenario in names for runtime in RUNTIMES]
    # A bounded pool keeps the run quick without sharing interpreter state:
    # each job still has its own process, stdout, stderr and timeout.
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
        futures = {
            pool.submit(run_one, RUNTIMES[runtime], scenario): (runtime, scenario)
            for runtime, scenario in jobs
        }
        results: dict[str, dict[str, dict[str, object]]] = {name: {} for name in names}
        for future in concurrent.futures.as_completed(futures):
            runtime, scenario = futures[future]
            results[scenario][runtime] = future.result()
    output = args.output
    if not output.is_absolute():
        output = ROOT / output
    data = {
        "schema_version": 1,
        "method": "one fresh OS process per scenario and runtime; no aggregate state",
        "generated_at": datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "probe": "test/tools/audit/freshness_probe.lua",
        "scenarios": names,
        "runtimes": {name: {"executable": str(exe), "version": version(exe)}
                     for name, exe in RUNTIMES.items()},
        "results": results,
    }
    # The base runner owns only the isolated Lua scenarios.  C-API, suite, CI
    # and directed-probe sections are separate audit inputs.  Preserve them
    # when refreshing the same complete base result, but never when a partial
    # --scenario run is written to the same file.
    if output.is_file():
        try:
            previous = json.loads(output.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            previous = {}
        if (previous.get("probe") == data["probe"]
                and previous.get("scenarios") == names):
            base_keys = set(data)
            for key, value in previous.items():
                if key not in base_keys:
                    data[key] = value
    data["composite_method"] = (
        "Base isolated results from run_isolated.py; supplemental C API, suite, "
        "targeted and CI sections are separate audit annotations. Use a separate "
        "--output when rerunning a partial base result."
    )
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    counts = {"ok": 0, "nonzero": 0, "timeout": 0, "stderr": 0}
    for by_runtime in results.values():
        for record in by_runtime.values():
            if record.get("timed_out"):
                counts["timeout"] += 1
            elif record.get("returncode") == 0:
                counts["ok"] += 1
            else:
                counts["nonzero"] += 1
            if record.get("stderr"):
                counts["stderr"] += 1
    print(f"wrote {output}; scenarios={len(names)}; executions={len(jobs)}; {counts}")
    return 0 if counts["timeout"] == 0 and counts["nonzero"] == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
