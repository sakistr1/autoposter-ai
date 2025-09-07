#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

ts="$(date +%Y%m%d-%H%M%S)"

# 1) Βρες ΟΛΑ τα router αρχεία
mapfile -t FILES < <(find "$ROOT" -maxdepth 6 -type f -path '*/routers/*.py')

if [ ${#FILES[@]} -eq 0 ]; then
  echo "❌ Δεν βρέθηκαν αρχεία routers/*.py"
  exit 1
fi

echo "→ Θα ελεγχθούν ${#FILES[@]} αρχεία."

patched_any=0
for f in "${FILES[@]}"; do
  cp -v "$f" "$f.bak.$ts"

  # Απενεργοποίησε ΟΛΑ τα decorators που δένουν /commit ή /previews/commit
  python3 - "$f" <<'PY' || { echo "❌ Patch failed on $f"; exit 1; }
import re, sys
from pathlib import Path
p = Path(sys.argv[1]); s = p.read_text(encoding="utf-8")

# Κάνε disable σε ΟΛΑ τα @router.post(.../commit...) ώστε να μη διεκδικούν πλέον το path.
s2, n = re.subn(
    r'(@router\.post\(\s*([\'"])(?:/previews/commit|/commit)\2[^)]*\))',
    r'#DISABLED:\1', s, flags=re.MULTILINE)

if n:
    p.write_text(s2, encoding="utf-8")
    print(f"Disabled {n} commit route(s)")
else:
    print("No commit route here")
PY

  patched_any=1
done

# 2) Βρες το κύριο previews.py για να βάλουμε το alias /commit -> fallback
CANDS=(
  "$ROOT/production_engine/routers/previews.py"
  "$ROOT/routers/previews.py"
  "$ROOT/backend/routers/previews.py"
)
PREV=""
for p in "${CANDS[@]}"; do [[ -f "$p" ]] && PREV="$p" && break; done
if [[ -z "$PREV" ]]; then
  PREV="$(grep -RIl --include='*.py' 'commit_preview_fallback' "$ROOT" | head -n1 || true)"
fi
[[ -z "$PREV" ]] && { echo "❌ Δεν βρέθηκε previews.py με commit_preview_fallback"; exit 2; }

# 3) Πρόσθεσε alias /commit -> commit_preview_fallback (αν λείπει)
python3 - "$PREV" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1]); t = p.read_text(encoding="utf-8")

if "def commit_preview_fallback" not in t:
    print("❌ commit_preview_fallback ΔΕΝ υπάρχει — σταμάτα.", file=sys.stderr)
    sys.exit(3)

if '@router.post("/commit")' not in t and "@router.post('/commit')" not in t:
    t += '''

@router.post("/commit")
def _commit_proxy_to_fallback(payload: dict, request=None):
    # Router prefix "/previews" => πλήρες path: /previews/commit
    return commit_preview_fallback(payload, request)
'''
    p.write_text(t, encoding="utf-8")
    print("✅ Προστέθηκε alias /commit -> fallback")
else:
    print("ℹ️ Alias /commit υπάρχει ήδη")
PY

python3 -m py_compile "$PREV" && echo "✅ Syntax OK ($PREV)"

echo "✅ Ολοκληρώθηκε. Κάνε reload/restart τον uvicorn αν δεν τρέχει με --reload."
