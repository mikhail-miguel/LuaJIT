"""DEBT-043. Check the block-style references used in this repository."""
import re
import sys
from pathlib import Path

field = re.compile(r"^\s*(?:-\s*)?(uses|container|image):\s*(.*?)\s*$")
matrix = {"$" + "{{ matrix." + key + " }}" for key in ("container", "image")}


def pinned(key, value):
    if key == "uses":
        return value.startswith("./") or re.fullmatch(r"[^@\s]+@[0-9a-f]{40}", value)
    if key == "container" and value in matrix:
        return True
    return re.fullmatch(r"[^@\s]+@sha256:[0-9a-f]{64}", value)


def check(path):
    errors = []
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        match = field.match(line.partition("#")[0])
        if match and not pinned(match[1], match[2].strip("'\"")):
            errors.append(f"{path}:{n}: {line.strip()}")
    return errors


if __name__ == "__main__":
    files = sorted(Path(".github/workflows").glob("*.y*ml"))
    if not files:
        sys.exit("no workflows found")
    errors = [error for path in files for error in check(path)]
    if errors:
        sys.exit("\n".join(errors))
    print(f"DEBT-043: {len(files)} workflows checked")
