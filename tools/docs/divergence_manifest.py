#!/usr/bin/env python3
"""Generate the executable-audit manifest from Git's real path history.

This is an audit utility, not a code generator for LuaJIT.  It never changes
source code.  The companion divergence.py verifies the resulting JSON.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASE = "b82d612fe6d4d9901e63cb9fb9d7ddd201b03180"
OUT = ROOT / "docs/audit/divergence-manifest.json"
SNAPSHOT = "097c5a1ba7b6b98580a7a706e39a6e35226637cd"


def git(*args: str, text: bool = True):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=text)


def actual_diff() -> dict[str, str]:
    raw = git("diff", "--name-status", "--no-renames", "-z", BASE, "--", text=False)
    fields = raw.split(b"\0")
    if fields and fields[-1] == b"":
        fields.pop()
    result: dict[str, str] = {}
    for status, path in zip(fields[::2], fields[1::2]):
        result[path.decode("utf-8", "surrogateescape")] = status.decode()[0]
    for path in git("ls-files", "--others", "--exclude-standard", "-z", text=False).split(b"\0"):
        if path:
            result[path.decode("utf-8", "surrogateescape")] = "A"
    return result


def head_tree() -> set[str]:
    """Paths present in HEAD, before this audit's worktree files are added."""
    return set(git("ls-tree", "-r", "--name-only", "HEAD").splitlines())


def history() -> dict[str, dict[str, str]]:
    raw = git(
        "log", "--full-history", "--no-merges", "--format=%H%x1f%s%x1f%b%x1e",
        f"{BASE}..HEAD",
    )
    result: dict[str, dict[str, str]] = {}
    for record in raw.split("\x1e"):
        record = record.strip("\n")
        if not record:
            continue
        parts = record.split("\x1f", 2)
        if len(parts) == 3:
            result[parts[0]] = {
                "subject": parts[1], "body": parts[2],
                "text": parts[1] + "\n" + parts[2],
            }
    return result


STRONG_FEATURE = re.compile(
    r"feat(?:\(|:)|compat(?:\(|:)|from lua|lua 5\.[2345]|utf8|strpack|string\.pack|"
    r"table\.create|__len|__pairs|__ipairs|__gc|__idiv|__call|userval|"
    r"to-be-closed|<close>|<const>|coroutine\.close|setcstacklimit|"
    r"table\.unpack|\bidiv\b|lexical|_ENV|for read.only|resetthread", re.I,
)
FIX = re.compile(r"\bfix|bug|debt|corre[çc]|corrig|defect|crash|segfault|overflow|assert|race|leak", re.I)
ARCH = re.compile(r"arm|ppc|mips|riscv|s390x|loongarch|x86|windows|msvc|multiarch|toolchain|vm_|dis_", re.I)


def path_context(path: str, commit: dict[str, str]) -> list[str]:
    """Return paragraphs that explicitly name this path.

    The subject is context only when it names the path itself.  In particular,
    a multi-file commit's subject must not become provenance for every file it
    touches.  Basenames are accepted because project commit messages commonly
    write ``lib_utf8.c`` instead of the full ``src/lib_utf8.c`` path.
    """
    basename = Path(path).name

    def mentions(value: str) -> bool:
        return path in value or basename in value or (
            basename == "lj_lib.h" and "lj_lib.c/h" in value
        )

    chunks = []
    if mentions(commit["subject"]):
        chunks.append(commit["subject"])
    chunks.extend(
        chunk for chunk in re.split(r"\n\s*\n", commit["body"]) if mentions(chunk)
    )
    return chunks


def explicit_origins(path: str, commit: dict[str, str]) -> list[str]:
    """Extract provenance only when the commit ties it to this path.

    This is intentionally an under-approximation.  A repository, hash, PR or
    Lua version is recorded only when the commit associates it with this path;
    otherwise the manifest says ``não rastreada`` instead of guessing.
    """
    text = commit["text"]
    subject = commit["subject"]
    body = commit["body"]
    contexts = path_context(path, commit)
    found: list[str] = []

    def add(value: str) -> None:
        if value not in found:
            found.append(value)

    def mentions_path(value: str) -> bool:
        basename = Path(path).name
        return path in value or basename in value or (
            basename == "lj_lib.h" and "lj_lib.c/h" in value
        )

    # Documentation and CI text never supplies a source-code port origin.
    if not path.startswith((".github/", "docs/")):
        # A cherry-pick is attributable to an architecture-specific path when
        # the subject names that architecture.  For any other path require the
        # path and cherry-pick marker in the same paragraph.
        for h in re.findall(r"cherry picked from commit\s+([0-9a-f]{40})", text, re.I):
            if "s390x" in path.lower() and "s390x" in subject.lower():
                add("openresty/luajit2 " + h)
            elif any(mentions_path(c) and re.search(r"cherry picked from commit", c, re.I)
                     for c in contexts):
                add("openresty/luajit2 " + h)

        # The thread.exdata commit has a feature-level subject with the two
        # hashes and a body list of affected files.  Require both the feature
        # and this path; do not copy the hashes to every file in the commit.
        thread_hashes = re.findall(r"\b(?:c844a613|341aded9)\b", subject)
        if (thread_hashes and "thread.exdata" in subject.lower()
                and "openresty" in text.lower()
                and any(mentions_path(c) for c in re.split(r"\n\s*\n", body))):
            for h in thread_hashes:
                add("openresty/luajit2 " + h)

        # This origin is specific to the one adapted gdb script, not to other
        # files in the same commit.
        if path == "src/luajit-gdb.py" and re.search(
                r"tarantool/luajit\s+7396a120", text, re.I):
            add("tarantool/luajit 7396a120")

        architecture_origins = (
            (r"LuaJIT#875|PR\s+#875|pull request\s+#875", "loongarch",
             "LuaJIT/LuaJIT PR #875 (sophie-zhao:v2.1-loongarch64)"),
            (r"plctlab/LuaJIT|riscv64-v2\.1-branch", "riscv",
             "plctlab/LuaJIT riscv64-v2.1-branch"),
            (r"v2\.1-agentzh", "s390x", "openresty/luajit2 v2.1-agentzh"),
        )
        for pattern, marker, origin in architecture_origins:
            if not re.search(pattern, text, re.I):
                continue
            # Either the origin and path occur in one explicit paragraph, or
            # the subject names the same architecture as an architecture-
            # specific path.  Shared files in a multi-file port stay untracked
            # unless their own paragraph makes the association.
            if any(re.search(pattern, c, re.I) and mentions_path(c) for c in contexts) or (
                marker in path.lower() and re.search(marker, subject, re.I)
            ):
                add(origin)

    # A Lua version is an origin of source, not a port commit.  Require an
    # explicit port statement in a paragraph that names this source file.
    if path.startswith("src/"):
        port_words = re.compile(r"faithful port|port of|porte de|porte da|portado", re.I)
        for context in contexts:
            if not port_words.search(context):
                continue
            for version in re.findall(r"Lua\s+(5\.[2345](?:\.\d+)?)", context, re.I):
                if version in ("5.2.4", "5.3.6", "5.4.8", "5.4.9", "5.5.1"):
                    add(f"Lua {version} (fonte oficial; commit de porte não rastreado)")
    return found


def category(path: str, texts: list[dict[str, str]]) -> str:
    if path.startswith(("tools/docs/", "test/")) or path.endswith("luajit-gdb.py"):
        return "infraestrutura de teste"
    if path.startswith(".github/workflows/"):
        return "build" if "release" in path else "infraestrutura de teste"
    if path.startswith("docs/") or path == "README.md" or path.endswith(".md"):
        return "documentação"
    if path in (".gitignore", "Makefile") or path.startswith(("tools/packaging/", "tools/toolchain/")):
        return "build"
    if not path.startswith("src/"):
        return "infraestrutura de teste"
    if (
        path.startswith(("src/vm_", "src/jit/dis_", "src/lj_asm_", "src/lj_emit_", "src/lj_target_"))
        or path in ("src/Makefile", "src/Makefile.dep", "src/msvcbuild.bat")
        or path.startswith("src/host/")
    ):
        return "build"

    # The consolidated snapshot has a broad subject and is not useful as
    # evidence for an individual file's category.  Use the specific commits.
    specific = [t for t in texts if t.get("hash") != SNAPSHOT]
    subjects = "\n".join(t["subject"] for t in specific)
    if STRONG_FEATURE.search(subjects):
        return "recurso de compatibilidade"
    if FIX.search(subjects):
        return "correção de defeito"
    if path.startswith("src/lib_") or path in {
        "src/lj_api.c", "src/lj_meta.c", "src/lj_parse.c", "src/lj_gc.c",
        "src/lj_state.c", "src/lj_lex.c", "src/lj_lex.h", "src/lua.h", "src/lualib.h",
    }:
        return "recurso de compatibilidade"
    return "correção de defeito"


def risk_for(path: str, cat: str) -> tuple[str, str]:
    high = (
        path in {
            "src/lj_parse.c", "src/lj_lex.c", "src/lj_lex.h", "src/lj_bc.h", "src/lj_bc.c",
            "src/lj_bcdump.h", "src/lj_bcread.c", "src/lj_bcwrite.c", "src/lj_record.c",
            "src/lj_gc.c", "src/lj_gc.h", "src/lj_meta.c", "src/lj_meta.h", "src/lj_obj.h",
            "src/lj_state.c", "src/lj_state.h", "src/lj_api.c", "src/lj_udata.c",
            "src/lj_tab.c", "src/lj_tab.h", "src/lj_opt_narrow.c", "src/lj_opt_loop.c",
            "src/lj_opt_fold.c", "src/lj_trace.c", "src/lj_vmmath.c", "src/lj_carith.c",
        }
        or path.startswith(("src/vm_", "src/lj_asm_", "src/lj_emit_"))
        or path in ("Makefile", "src/Makefile", "src/Makefile.dep")
        or "release" in path
    )
    if high:
        return "alto", "camada central de VM/build ou publicação; conflito pode quebrar ABI, bytecode ou artefatos"
    if path.startswith(("src/", ".github/")):
        return "médio", "código ou automation com possível efeito em builds e testes"
    if path.startswith(("test/", "tools/")):
        return "médio", "sonda ou gate pode mascarar regressão ou alterar a contagem"
    if cat == "documentação":
        return "baixo", "somente documentação; conflito limitado ao texto compartilhado"
    return "baixo", "mudança isolada sem efeito funcional direto"


def probe_for(path: str) -> str:
    if path in ("docs/audit/divergence-manifest.json", "tools/docs/divergence.py"):
        return "python3 tools/docs/divergence.py; make docscheck"
    if path == "tools/docs/divergence_manifest.py":
        return "PYTHONDONTWRITEBYTECODE=1 python3 -B tools/docs/divergence_manifest.py; python3 tools/docs/divergence.py"
    if path in ("docs/audit/divergence-results.json", "test/tools/audit/freshness_probe.lua", "test/tools/audit/run_isolated.py"):
        return "PYTHONDONTWRITEBYTECODE=1 python3 -B test/tools/audit/run_isolated.py; python3 tools/docs/divergence.py"
    if path.startswith("docs/") or path == "README.md":
        return "make docscheck"
    if path == "test/tools/inventory.lua" or path in ("docs/compat/matrix.md", "docs/compat/baseline.txt"):
        return "src/luajit test/tools/inventory.lua; make docscheck"
    if path.startswith(("test/", "tools/")):
        return "src/luajit test/run.lua; make -s compat"
    if path.startswith(("src/", ".github/")) or path in ("Makefile", ".gitignore"):
        return "make -s compat; git log --full-history -- " + path
    return "make -s compat"


def main() -> None:
    actual = actual_diff()
    rel_out = OUT.relative_to(ROOT).as_posix()
    actual.setdefault(rel_out, "A")
    commits = history()
    paths_in_head = head_tree()
    entries = []
    for path in sorted(actual):
        log = git("log", "--full-history", "--no-merges", "--format=%H", f"{BASE}..HEAD", "--", path).splitlines()
        if not log:
            if path in paths_in_head:
                raise RuntimeError(
                    f"{path}: tracked path has no commit in {BASE}..HEAD; "
                    "refusing to use HEAD as provenance for a worktree edit"
                )
            log = ["HEAD"]  # new worktree file; never a fabricated hash
        texts = []
        for commit in log:
            if commit in commits:
                item = dict(commits[commit])
                item["hash"] = commit
                texts.append(item)
        origins = []
        for text in texts:
            for origin in explicit_origins(path, text):
                if origin not in origins:
                    origins.append(origin)
        if not origins:
            if path.startswith(("docs/", ".github/")) or path in ("Makefile", ".gitignore") or path.startswith("tools/packaging/"):
                origins = ["não aplicável (sem porte de código)"]
            else:
                origins = ["não rastreada"]
        cat = category(path, texts)
        risk, risk_reason = risk_for(path, cat)
        latest = texts[0]["subject"] if texts else "arquivo novo desta auditoria"
        if not texts:
            evidence = "Arquivo novo desta auditoria; HEAD é marcador simbólico, não um commit histórico."
        elif all(t["hash"] == SNAPSHOT for t in texts):
            evidence = "Somente o snapshot consolidado toca este caminho; categoria conservadora por subsystem, sem origem inferida."
        else:
            evidence = f"Commit mais recente no histórico do caminho: {latest}."
        justification = (
            f"{evidence} Risco {risk}: {risk_reason}. "
            + ("Origem extraída de mensagens/docs explícitos." if not origins[0].startswith("não ") else "Nenhuma origem de porte foi inferida.")
        )
        entries.append({
            "path": path, "status": actual[path], "category": cat, "commits": log,
            "origin": "; ".join(origins), "probe": probe_for(path), "risk": risk,
            "justification": justification,
        })
    data = {
        "schema_version": 1,
        "base": BASE,
        "generated_at": os.environ.get(
            "LUAJIT_AUDIT_TIMESTAMP",
            datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        ),
        "methodology": [
            "Diff real: git diff --name-status --no-renames -z BASE, acrescido de arquivos não rastreados não ignorados.",
            "Commits: git log --full-history --no-merges BASE..HEAD -- PATH; HEAD é marcador simbólico somente para arquivos novos desta auditoria.",
            "Categoria, origem, sonda e risco são campos de auditoria; lacunas de proveniência são declaradas, nunca preenchidas por suposição.",
        ],
        "entries": entries,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {OUT} with {len(entries)} entries")
    print(Counter(e["category"] for e in entries))


if __name__ == "__main__":
    main()
