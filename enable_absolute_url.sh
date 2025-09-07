#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Βρες previews.py
CANDS=(
  "$ROOT/production_engine/routers/previews.py"
  "$ROOT/routers/previews.py"
  "$ROOT/backend/routers/previews.py"
)
FILE=""
for p in "${CANDS[@]}"; do [[ -f "$p" ]] && FILE="$p" && break; done
[[ -z "$FILE" ]] && FILE="$(grep -RIl --include='*.py' 'commit_preview_fallback' "$ROOT" | head -n1 || true)"
[[ -z "$FILE" ]] && { echo "❌ Δεν βρέθηκε previews.py"; exit 1; }

echo "→ Patching: $FILE"
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$FILE" <<'PY'
from pathlib import Path
import re, sys

path = Path(sys.argv[1])
txt = path.read_text(encoding="utf-8")

def insert_import_request(s: str) -> str:
    if "from fastapi import Request" in s:
        return s
    lines = s.splitlines(True)

    # βρες το τελευταίο from __future__ για να βάλουμε αμέσως μετά
    last_future_idx = -1
    for i, ln in enumerate(lines):
        if ln.lstrip().startswith("from __future__ import"):
            last_future_idx = i

    insert_idx = last_future_idx + 1 if last_future_idx >= 0 else 0
    # παράκαμψε πιθανές κενές γραμμές αμέσως μετά
    while insert_idx < len(lines) and lines[insert_idx].strip() == "":
        insert_idx += 1

    lines.insert(insert_idx, "from fastapi import Request\n")
    return "".join(lines)

# 1) Βάλε import Request στη σωστή θέση
txt = insert_import_request(txt)

# 2) Διόρθωσε signatures ώστε να πάρουν κανονικό Request (όχι string/None)
# commit_preview_fallback
txt = re.sub(
    r'def\s+commit_preview_fallback\s*\(\s*payload:\s*dict\s*,\s*request\s*=\s*None\s*\)\s*:',
    r'def commit_preview_fallback(payload: dict, request: Request):',
    txt
)
txt = re.sub(
    r'def\s+commit_preview_fallback\s*\(\s*payload:\s*dict\s*,\s*request:\s*["\']?Request["\']?\s*=\s*None\s*\)\s*:',
    r'def commit_preview_fallback(payload: dict, request: Request):',
    txt
)

# _commit_proxy_to_fallback (alias /commit)
txt = re.sub(
    r'def\s+_commit_proxy_to_fallback\s*\(\s*payload:\s*dict\s*,\s*request\s*=\s*None\s*\)\s*:',
    r'def _commit_proxy_to_fallback(payload: dict, request: Request):',
    txt
)
txt = re.sub(
    r'def\s+_commit_proxy_to_fallback\s*\(\s*payload:\s*dict\s*,\s*request:\s*["\']?Request["\']?\s*=\s*None\s*\)\s*:',
    r'def _commit_proxy_to_fallback(payload: dict, request: Request):',
    txt
)

# 3) Σιγουρέψου ότι στο σώμα χρησιμοποιείται το request για absolute_url
# (το fallback που βάλαμε ήδη το υπολογίζει, απλώς τώρα θα είναι non-null)
path.write_text(txt, encoding="utf-8")
print("✅ Patched imports & signatures for Request")
PY

python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
echo "ℹ️ Αν τρέχεις uvicorn με --reload, θα φορτώσει μόνο του. Αλλιώς κάνε restart."
