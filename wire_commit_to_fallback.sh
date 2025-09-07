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
import sys, re

path = Path(sys.argv[1])
txt = path.read_text(encoding="utf-8")

# Βεβαιώσου ότι υπάρχει η fallback υλοποίηση
if "def commit_preview_fallback" not in txt:
    print("❌ Δεν βρέθηκε commit_preview_fallback στο previews.py", file=sys.stderr)
    sys.exit(2)

# Αν δεν υπάρχει ήδη alias στο "/commit", πρόσθεσέ το στο τέλος
if '@router.post("/commit")' not in txt and "@router.post('/commit')" not in txt:
    txt += '''

@router.post("/commit")
def commit_preview_alias_to_fallback(payload: dict, request=None):
    # Router prefix "/previews" => πλήρες path: /previews/commit
    return commit_preview_fallback(payload, request)
'''
    print("✅ Προστέθηκε alias /commit -> commit_preview_fallback")

path.write_text(txt, encoding="utf-8")
PY

python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
