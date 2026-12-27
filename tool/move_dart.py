"""Move Dart files or folders and rewrite every import, export and part URI.

Usage: python tool/move_dart.py MAP.json [--dry-run]

MAP.json is a JSON object of repository-relative source -> destination paths.
A source may be a file or a folder. Relative URIs stay relative and
`package:immichtv/` URIs stay package URIs. Files are moved with `git mv`.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import PurePosixPath

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
PACKAGE = "immichtv"
SCAN = ("lib", "test", "integration_test", "test_driver")
DIRECTIVE = re.compile(r"^(\s*(?:import|export|part(?:\s+of)?)\b[^;]*;)", re.M | re.S)
URI = re.compile(r"(['\"])([^'\"]+\.dart)\1")


def rel(path: str) -> str:
    return os.path.relpath(path, ROOT).replace(os.sep, "/")


def dart_files() -> list[str]:
    files = []
    for top in SCAN:
        base = os.path.join(ROOT, top)
        for folder, _, names in os.walk(base):
            files += [rel(os.path.join(folder, n)) for n in names if n.endswith(".dart")]
    return files


def expand(mapping: dict[str, str], files: list[str]) -> dict[str, str]:
    moves: dict[str, str] = {}
    for src, dst in mapping.items():
        src, dst = src.strip("/"), dst.strip("/")
        if src.endswith(".dart"):
            moves.setdefault(src, dst)
            continue
        for f in files:
            if f.startswith(src + "/"):
                # An earlier, more specific entry wins.
                moves.setdefault(f, dst + f[len(src):])
    return moves


def resolve(owner: str, uri: str) -> str | None:
    if uri.startswith("package:"):
        prefix = f"package:{PACKAGE}/"
        return "lib/" + uri[len(prefix):] if uri.startswith(prefix) else None
    if ":" in uri:
        return None
    joined = os.path.normpath(os.path.join(os.path.dirname(owner), uri))
    return joined.replace(os.sep, "/")


def render(owner_new: str, target_new: str, was_package: bool) -> str:
    if was_package:
        return f"package:{PACKAGE}/" + target_new[len("lib/"):]
    start = str(PurePosixPath(owner_new).parent)
    return os.path.relpath(target_new, start).replace(os.sep, "/")


def main() -> int:
    args = sys.argv[1:]
    dry = "--dry-run" in args
    mapping = json.load(open(next(a for a in args if not a.startswith("--")), encoding="utf-8"))
    files = dart_files()
    moves = expand(mapping, files)
    changed = 0
    for f in files:
        path = os.path.join(ROOT, f)
        text = open(path, encoding="utf-8").read()
        owner_new = moves.get(f, f)

        def fix_directive(match: re.Match[str]) -> str:
            def fix_uri(m: re.Match[str]) -> str:
                quote, uri = m.group(1), m.group(2)
                target = resolve(f, uri)
                if target is None:
                    return m.group(0)
                target_new = moves.get(target, target)
                if target_new == target and owner_new == f:
                    return m.group(0)
                return quote + render(owner_new, target_new, uri.startswith("package:")) + quote

            return URI.sub(fix_uri, match.group(1))

        new = DIRECTIVE.sub(fix_directive, text)
        if new != text:
            changed += 1
            if not dry:
                open(path, "w", encoding="utf-8", newline="").write(new)
    for src, dst in moves.items():
        print(f"move {src} -> {dst}")
        if not dry:
            os.makedirs(os.path.join(ROOT, os.path.dirname(dst)), exist_ok=True)
            subprocess.run(["git", "mv", src, dst], cwd=ROOT, check=True)
    print(f"{len(moves)} moved, {changed} files rewritten{' (dry run)' if dry else ''}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
