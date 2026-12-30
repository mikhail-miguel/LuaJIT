#!/usr/bin/env python3
"""Compare the fork divergence manifest with the real Git diff.

The manifest is deliberately a data file, not a second hand-maintained list of
files.  This program is the executable check: a file absent from the manifest,
a manifest entry absent from the diff, or a changed status is an error.

Run from any directory; paths are resolved relative to the repository root.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_BASE = "b82d612fe6d4d9901e63cb9fb9d7ddd201b03180"
DEFAULT_MANIFEST = "docs/audit/divergence-manifest.json"
CATEGORIES = {
    "recurso de compatibilidade",
    "correção de defeito",
    "infraestrutura de teste",
    "documentação",
    "build",
}
STATUSES = {"A", "M", "D"}
RISKS = {"alto", "médio", "baixo"}
HASH_RE = re.compile(r"^[0-9a-f]{40}$")
ORIGIN_HASH_RE = re.compile(r"(?:openresty/luajit2|tarantool/luajit)\s+([0-9a-f]{7,40})")


class GitError(RuntimeError):
    pass


def git(*args: str) -> str:
    """Run Git without a shell and return decoded stdout."""
    proc = subprocess.run(
        ["git", *args], cwd=ROOT, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, check=False,
    )
    if proc.returncode:
        message = proc.stderr.decode("utf-8", "replace").strip()
        raise GitError(f"git {' '.join(args)}: {message}")
    return proc.stdout.decode("utf-8", "surrogateescape")


def actual_diff(base: str) -> dict[str, str]:
    """Return path -> status for HEAD plus the current worktree.

    ``git diff base`` includes tracked worktree edits.  Untracked files are
    added explicitly, which matters while the audit files are being created
    and before the first commit of this round.
    """
    raw = git("diff", "--name-status", "--no-renames", "-z", base, "--")
    fields = raw.split("\0")
    if fields and fields[-1] == "":
        fields.pop()
    if len(fields) % 2:
        raise GitError("unexpected --name-status -z output")
    result: dict[str, str] = {}
    for status, path in zip(fields[::2], fields[1::2]):
        # --no-renames keeps this to A/M/D/T; retain the first letter for the
        # few possible type changes and let the manifest validator report it.
        result[path] = status[0]
    untracked = git("ls-files", "--others", "--exclude-standard", "-z")
    for path in untracked.split("\0"):
        if path:
            result[path] = "A"
    return result


def load_manifest(path: Path, base: str) -> list[dict[str, Any]]:
    with path.open(encoding="utf-8") as handle:
        data = json.load(handle)
    if not isinstance(data, dict):
        raise ValueError("o manifesto deve ser um objeto JSON")
    if data.get("base") != base:
        raise ValueError(f"base do manifesto é {data.get('base')!r}, não {base!r}")
    entries = data.get("entries")
    if not isinstance(entries, list):
        raise ValueError("entries deve ser uma lista")
    return entries


def validate_entry(entry: Any, index: int, errors: list[str]) -> dict[str, Any] | None:
    where = f"entry #{index + 1}"
    if not isinstance(entry, dict):
        errors.append(f"{where}: deve ser um objeto")
        return None
    required = ("path", "status", "category", "commits", "origin", "probe", "risk", "justification")
    missing = [key for key in required if key not in entry]
    if missing:
        errors.append(f"{where}: campos ausentes: {', '.join(missing)}")
        return None
    path = entry["path"]
    if not isinstance(path, str) or not path or path.startswith("/") or ".." in Path(path).parts:
        errors.append(f"{where}: caminho inválido: {path!r}")
        return None
    where = f"{where} ({path})"
    if not isinstance(entry["status"], str) or entry["status"] not in STATUSES:
        errors.append(f"{where}: status inválido {entry['status']!r}")
    if not isinstance(entry["category"], str) or entry["category"] not in CATEGORIES:
        errors.append(f"{where}: categoria inválida {entry['category']!r}")
    if not isinstance(entry["risk"], str) or entry["risk"] not in RISKS:
        errors.append(f"{where}: risco inválido {entry['risk']!r}")
    if (path.startswith("src/") and isinstance(entry["origin"], str)
            and entry["origin"].startswith("não aplicável")):
        errors.append(f"{where}: código-fonte não pode ser marcado como não aplicável")
    commits = entry["commits"]
    if not isinstance(commits, list) or not commits or not all(isinstance(c, str) and c for c in commits):
        errors.append(f"{where}: commits deve ser uma lista não vazia de strings")
    elif len(set(commits)) != len(commits):
        errors.append(f"{where}: commit duplicado")
    for key in ("origin", "probe", "risk", "justification"):
        if not isinstance(entry[key], str) or not entry[key].strip():
            errors.append(f"{where}: {key} deve ser texto não vazio")
    return entry


def compare(
    entries: list[dict[str, Any]], actual: dict[str, str], base: str,
) -> list[str]:
    """Return all discrepancies, without stopping at the first one."""
    errors: list[str] = []
    registered: dict[str, dict[str, Any]] = {}
    valid_entries: list[dict[str, Any]] = []
    for index, raw_entry in enumerate(entries):
        entry = validate_entry(raw_entry, index, errors)
        if entry is not None:
            valid_entries.append(entry)
            path = entry["path"]
            if path in registered:
                errors.append(f"registro duplicado: {path}")
            else:
                registered[path] = entry

    for path in sorted(set(actual) - set(registered)):
        errors.append(f"divergência não registrada: {path} ({actual[path]})")
    for path in sorted(set(registered) - set(actual)):
        errors.append(f"registro sem diff: {path}")
    for path in sorted(set(actual) & set(registered)):
        if actual[path] != registered[path]["status"]:
            errors.append(
                f"status divergente: {path}: diff={actual[path]}, manifesto={registered[path]['status']}"
            )

    # Validate attribution independently of the path comparison.  Full hashes
    # must be real commits in base..HEAD and must touch the named path.  HEAD
    # is a symbolic marker only for files introduced by this audit in the
    # worktree; a file already in the HEAD diff needs its real path history.
    try:
        reachable = set(git("rev-list", f"{base}..HEAD").splitlines())
        head_paths = set(git(
            "diff", "--name-only", "--no-renames", base, "HEAD", "--",
        ).splitlines())
        head_tree = set(git("ls-tree", "-r", "--name-only", "HEAD").splitlines())
    except GitError as exc:
        errors.append(str(exc))
        reachable = set()
        head_paths = set()
        head_tree = set()
    path_commits: dict[str, set[str]] = {}
    commit_messages: dict[str, str] = {}
    for path, entry in sorted(registered.items()):
        commits = entry.get("commits", [])
        if not isinstance(commits, list):
            continue
        for commit in commits:
            if not isinstance(commit, str):
                continue
            if commit == "HEAD":
                if path not in actual:
                    errors.append(f"HEAD simbólico sem diff: {path}")
                elif path in head_paths or path in head_tree:
                    errors.append(
                        f"HEAD simbólico indevido em {path}: use o commit real; "
                        "HEAD é permitido somente para arquivo novo do worktree"
                    )
                continue
            if not HASH_RE.fullmatch(commit):
                errors.append(f"commit inválido em {path}: {commit!r}; use hash completo ou HEAD")
                continue
            if commit not in reachable:
                errors.append(f"commit fora de {base}..HEAD em {path}: {commit}")
                continue
            if path not in path_commits:
                try:
                    path_commits[path] = set(git(
                        "log", "--full-history", "--no-merges", "--format=%H",
                        f"{base}..HEAD", "--", path,
                    ).splitlines())
                except GitError as exc:
                    errors.append(str(exc))
                    path_commits[path] = set()
            if commit not in path_commits[path]:
                errors.append(f"commit não toca {path}: {commit}")

    # External hashes in an origin must occur in at least one registered
    # commit message.  This does not prove semantic provenance (the generator
    # applies the path-scoped rules), but it rejects invented attributions.
    for path, entry in sorted(registered.items()):
        origin = entry.get("origin")
        commits = entry.get("commits")
        if not isinstance(origin, str) or not isinstance(commits, list):
            continue
        messages: list[str] = []
        for commit in commits:
            if not isinstance(commit, str) or commit == "HEAD" or not HASH_RE.fullmatch(commit):
                continue
            if commit not in reachable:
                continue
            if commit not in commit_messages:
                try:
                    commit_messages[commit] = git("show", "-s", "--format=%B", commit)
                except GitError as exc:
                    errors.append(str(exc))
                    commit_messages[commit] = ""
            messages.append(commit_messages[commit])
        message_text = "\n".join(messages)
        for match in ORIGIN_HASH_RE.finditer(origin):
            if match.group(1) not in message_text:
                errors.append(
                    f"origem sem hash nos commits registrados em {path}: {match.group(0)}"
                )
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", default=DEFAULT_BASE)
    parser.add_argument("--manifest", default=DEFAULT_MANIFEST)
    args = parser.parse_args(argv)
    manifest_path = Path(args.manifest)
    if not manifest_path.is_absolute():
        manifest_path = ROOT / manifest_path
    try:
        entries = load_manifest(manifest_path, args.base)
        actual = actual_diff(args.base)
        errors = compare(entries, actual, args.base)
    except (OSError, ValueError, json.JSONDecodeError, GitError) as exc:
        print(f"verificador do manifesto: ERRO: {exc}", file=sys.stderr)
        return 2
    if errors:
        for error in errors:
            print(f"verificador do manifesto: ERRO: {error}", file=sys.stderr)
        print(
            f"verificador do manifesto: FALHOU; diff={len(actual)}; registros={len(entries)}; erros={len(errors)}",
            file=sys.stderr,
        )
        return 1
    categories: dict[str, int] = {}
    for entry in entries:
        category = entry["category"]
        categories[category] = categories.get(category, 0) + 1
    counts = ", ".join(f"{key}={categories[key]}" for key in sorted(categories))
    print(
        f"verificador do manifesto: OK; diff={len(actual)}; registros={len(entries)}; {counts}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
