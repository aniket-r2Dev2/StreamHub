#!/usr/bin/env python3
"""Keep authored UI copy, source, and documentation free of literal em dashes."""
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
TEXT_SUFFIXES = {
    ".swift", ".strings", ".stringsdict", ".xcstrings", ".storyboard", ".xib",
    ".plist", ".entitlements", ".pbxproj", ".json", ".yaml", ".yml", ".md",
    ".svg", ".html", ".css", ".js", ".mjs", ".cjs", ".py", ".txt",
}
FORBIDDEN = re.compile(r"\u2014|&m[d]ash;|&#0*8212;|&#x0*2014;", re.IGNORECASE)
paths = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode().split("\0")
errors = []
checked = 0
for path in paths:
    if not path or Path(path).suffix.lower() not in TEXT_SUFFIXES:
        continue
    checked += 1
    for number, line in enumerate((ROOT / path).read_text(encoding="utf-8").splitlines(), 1):
        if FORBIDDEN.search(line):
            errors.append(f"{path}:{number}: use ordinary punctuation instead of an em dash")
if errors:
    print("\n".join(errors), file=sys.stderr)
    sys.exit(1)
print(f"UI copy policy passed ({checked} tracked text files).")
