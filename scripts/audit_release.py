#!/usr/bin/env python3
"""Fail packaging or CI if local user paths, credentials, or private files are tracked."""
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[1]
if (root / ".git").exists():
    files = subprocess.check_output(
        ["git", "-C", str(root), "ls-files", "--cached", "--others", "--exclude-standard"],
        text=True,
    ).splitlines()
else:
    files = [
        str(p.relative_to(root))
        for p in root.rglob("*")
        if p.is_file() and ".build" not in p.parts and "Build" not in p.parts and "Dist" not in p.parts
    ]

errors = []
home = str(Path.home()).encode()
for name in files:
    p = root / name
    if any(part in p.parts for part in ("Build", "Dist", ".build", "xcuserdata")):
        errors.append(f"{name}: build/private directory must not be committed")
    if p.suffix.lower() in (".mov", ".mp4", ".log", ".p12", ".pem", ".key"):
        errors.append(f"{name}: forbidden user/secret artifact")
    if p.is_file():
        data = p.read_bytes()
        if home != b"/" and home in data:
            errors.append(f"{name}: contains local home path")
        if re.search(rb"(?<![A-Za-z0-9])(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|sk-[A-Za-z0-9]{32,})", data):
            errors.append(f"{name}: potential credential detected")

if errors:
    raise SystemExit("\n".join(errors))

print(f"Privacy audit passed: {len(files)} files checked.")
