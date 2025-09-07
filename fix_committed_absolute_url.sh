#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# βρες το previews.py που έχει το /committed fallback
CAND=$(grep -RIl --include='*.py' 'def _committed_fallback' "$ROOT" | head -n1 || true)
[[ -z "$CAND" ]] && { echo "❌ Δεν βρέθηκε _committed_fallback"; exit 1; }
echo "→ Πάτσαρω: $CAND"
cp -v "$CAND" "$CAND.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$CAND" <<'PY'
from pathlib import Path
import re, sys
p = Path(sys.argv[1]); s = p.read_text(encoding="utf-8"); orig = s

# 1) import Request αν λείπει
if "from fastapi import Request" not in s:
    s = s.replace("from fastapi import Depends", "from fastapi import Depends, Request")

# 2) Διόρθωσε signature να ζητά request: Request
s = re.sub(
    r"def _committed_fallback\(\s*limit: int = 50,\s*offset: int = 0,\s*request=?[^\)]*\)",
    'def _committed_fallback(limit: int = 50, offset: int = 0, request: Request = None)',
    s
)

# 3) Βεβαιώσου ότι φτιάχνουμε σωστά το base url
s = re.sub(
    r'base\s*=\s*""\s*?\n\s*try:\s*?\n\s*base\s*=\s*str\(request\.base_url\)\.rstrip\("/"\)\s*?\n\s*except Exception:\s*?\n\s*pass',
    'base = str(request.base_url).rstrip("/") if request else ""',
    s
)

if s != orig:
    p.write_text(s, encoding="utf-8")
    print("✅ Request injected & absolute_url will be filled")
else:
    print("ℹ️ Καμία αλλαγή")
PY

python3 -m py_compile "$CAND" && echo "✅ Syntax OK"
echo "ℹ️ Αν δεν τρέχεις uvicorn με --reload, κάνε restart."
