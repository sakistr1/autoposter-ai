#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Βρες αρχείο που έχει το app (εκεί που φαίνεται και το mount /generated)
CAND=$(grep -RIl --include='*.py' 'app\.mount\("/generated"' "$ROOT" | head -n1 || true)
if [[ -z "$CAND" ]]; then
  CAND=$(grep -RIl --include='*.py' 'app\s*=\s*FastAPI' "$ROOT" | head -n1 || true)
fi
[[ -z "$CAND" ]] && { echo "❌ Δεν βρέθηκε αρχείο με app=FastAPI"; exit 1; }

echo "→ File: $CAND"

# 1) Αν υπάρχει backup από παλιό patch, κάνε restore
BAK=$(ls -1t "${CAND}.bak."* 2>/dev/null | head -n1 || true)
if [[ -n "${BAK}" ]]; then
  echo "↺ Βρέθηκε backup: ${BAK} — επαναφορά πριν το νέο patch"
  cp -v "${BAK}" "${CAND}"
fi

# 2) Εφάρμοσε ασφαλές patch: προσθέτει route στο ΤΕΛΟΣ με imports μέσα στη συνάρτηση
python3 - "$CAND" <<'PY'
from pathlib import Path
import re, sys

p = Path(sys.argv[1])
s = p.read_text(encoding="utf-8")
orig = s

# Αν υπάρχει ήδη route για /post_{pid}.jpg, μην ξαναπροσθέσεις.
if re.search(r'/post_\{pid\}\.jpg', s):
    # Αν είναι @app.get(...), κάν'το GET+HEAD
    s = re.sub(r'@app\.get\(\s*["\']/post_\{pid\}\.jpg["\']\s*\)',
               '@app.api_route("/post_{pid}.jpg", methods=["GET","HEAD"])', s)
else:
    block = '''
@app.api_route("/post_{pid}.jpg", methods=["GET","HEAD"])
def _serve_post_jpg(pid: str):
    # imports μέσα στη συνάρτηση για να μην χαλάμε top-level δομές (π.χ. try:)
    from pathlib import Path as _Path
    from fastapi import HTTPException
    from fastapi.responses import FileResponse
    path = _Path("static/generated") / f"post_{pid}.jpg"
    if not path.exists():
        raise HTTPException(404, "Not Found")
    return FileResponse(path)
'''
    if not s.endswith("\n"):
        s += "\n"
    s += block

if s != orig:
    p.write_text(s, encoding="utf-8")
    print("✅ Προστέθηκε/διορθώθηκε route /post_{pid}.jpg με GET+HEAD (safe)")
else:
    print("ℹ️ Καμία αλλαγή — φαίνεται ήδη σωστό")
PY

# 3) Syntax check
python3 -m py_compile "$CAND" && echo "✅ Syntax OK"

echo "ℹ️ Αν δεν τρέχεις uvicorn με --reload, κάνε restart."
