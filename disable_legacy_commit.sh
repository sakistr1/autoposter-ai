#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

FILES=$(find "$ROOT" -maxdepth 5 -type f -name '*.py')

patched=0
for f in $FILES; do
  python3 - "$f" <<'PY' || { echo "❌ Patch failed on $f"; exit 1; }
import re, sys
from pathlib import Path
p = Path(sys.argv[1])
s = p.read_text(encoding="utf-8")

# Στόχευση ΜΟΝΟ του legacy: decorator + def commit_preview(
pattern = re.compile(
    r'(@router\.post\(\s*([\'"])(?:/previews/commit|/commit)\2[^)]*\)\s*\n'
    r'(?:\s*@.*\n)*\s*def\s+commit_preview\s*\()',
    flags=re.MULTILINE
)

def repl(m):
    dec = m.group(1)
    dec_new = re.sub(r'(/previews/commit|/commit)', '/commit-old', dec, count=1)
    return dec_new

s2, n = pattern.subn(lambda m: repl(m) + "", s)
if n:
    Path(sys.argv[1]).write_text(s2, encoding="utf-8")
    print(f"Patched {n} occurrence(s)")
else:
    print("No legacy commit here")
PY
  if [[ $? -eq 0 ]]; then patched=$((patched+1)); fi
done

echo "✅ Completed. Restart/reload uvicorn if needed."
