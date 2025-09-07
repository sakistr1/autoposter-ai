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
if [[ -z "$FILE" ]]; then
  FILE="$(find "$ROOT" -maxdepth 4 -type f -name 'previews.py' | head -n1 || true)"
fi
[[ -z "$FILE" ]] && { echo "❌ Δεν βρέθηκε previews.py"; exit 1; }
echo "→ Βρέθηκε: $FILE"

cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$FILE" <<'PY'
from pathlib import Path
import re, sys

path = Path(sys.argv[1])
txt = path.read_text(encoding="utf-8")

# Αν δεν υπάρχει ήδη alias στο "/commit", πρόσθεσέ το.
if '@router.post("/commit")' not in txt:
    # Βρες τη βασική fallback συνάρτηση commit_preview που βάλαμε.
    m = re.search(r'\n@router\.post\(["\']/previews/commit["\'][^)]*\)\s*\ndef\s+commit_preview\s*\(', txt)
    if not m:
        # Αν δεν την βρει με το /previews/commit, ψάξε σκέτο def commit_preview(
        m = re.search(r'\ndef\s+commit_preview\s*\(', txt)
    insert_at = txt.rfind('\n', 0, m.end()) if m else len(txt)

    alias = '''
@router.post("/commit")
def commit_preview_alias(body: "CommitIn", request: "Request"):
    # Alias για router με prefix="/previews"
    return commit_preview(body, request)
'''
    txt = txt[:insert_at] + alias + txt[insert_at:]

path.write_text(txt, encoding="utf-8")
print("✅ alias /commit προστέθηκε (αν έλειπε).")
PY

python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
