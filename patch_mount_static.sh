#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Βρες αρχείο που κάνει mount το /generated
FILE="$(grep -RIl --include='*.py' 'app\.mount\("/generated"' "$ROOT" | head -n1 || true)"
[[ -z "$FILE" ]] && { echo "❌ Δεν βρέθηκε app.mount(\"/generated\", ...)"; exit 1; }
echo "→ Πάτσαρω: $FILE"
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$FILE" <<'PY'
from pathlib import Path
import re, sys
p = Path(sys.argv[1]); s = p.read_text(encoding="utf-8")

# 1) import StaticFiles αν λείπει
if "from fastapi.staticfiles import StaticFiles" not in s:
    # βάλε το import κοντά στην κορυφή, μετά τα from __future__
    lines = s.splitlines(True)
    idx = 0
    for i,l in enumerate(lines):
        if l.lstrip().startswith("from __future__ import"):
            idx = i+1
    while idx < len(lines) and lines[idx].strip()=="":
        idx += 1
    lines.insert(idx, "from fastapi.staticfiles import StaticFiles\n")
    s = "".join(lines)

# 2) mount /static αν δεν υπάρχει ήδη
if 'app.mount("/static",' not in s and "app.mount('/static'," not in s:
    s = re.sub(r'(app\.mount\("/generated".*?\)\s*)',
               r'\1\napp.mount("/static", StaticFiles(directory="static"), name="static")\n',
               s, count=1, flags=re.DOTALL)
p.write_text(s, encoding="utf-8")
print("✅ Προστέθηκε app.mount('/static', StaticFiles(...))")
PY

# syntax check
python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
