#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# εντόπισε previews.py
CAND=$(grep -RIl --include='*.py' '@router.get\("/committed"' "$ROOT" | head -n1 || true)
[[ -z "$CAND" ]] && CAND=$(ls -1 production_engine/routers/previews.py 2>/dev/null || true)
[[ -z "$CAND" ]] && { echo "❌ Δεν βρέθηκε previews.py με /committed"; exit 1; }

echo "→ Πάτσαρω: $CAND"
cp -v "$CAND" "$CAND.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$CAND" <<'PY'
from pathlib import Path
import re, sys

p = Path(sys.argv[1]); s = p.read_text(encoding="utf-8"); orig = s

# 1) Απενεργοποίησε υπάρχον decorator του /committed (να μην υπάρχουν δύο)
s = re.sub(r'@router\.get\(\s*["\']/committed["\'][^)]*\)', r'#DISABLED:\g<0>', s)

# 2) Πρόσθεσε νέο handler με disk fallback
block = r'''
@router.get("/committed")
def _committed_fallback(limit: int = 50, offset: int = 0, request=None, user=Depends(get_current_user)):
    # imports μέσα στη συνάρτηση για να μην πειράζουμε top-level
    from pathlib import Path as _Path
    import os, time
    base = ""
    try:
        base = str(request.base_url).rstrip("/")
    except Exception:
        pass
    gen = _Path("static/generated")
    items = []
    if gen.exists():
        posts = sorted(gen.glob("post_*.jpg"), key=lambda x: x.stat().st_mtime, reverse=True)
        for pth in posts:
            name = pth.stem  # post_<id>
            try:
                _id = name.split("_", 1)[1]
            except Exception:
                continue
            rel = f"/generated/post_{_id}.jpg"
            absu = f"{base}{rel}" if base else None
            # id πεδίο – αρκετά UIs περιμένουν αριθμητικό ως string
            items.append({
                "id": _id,
                "url": rel,
                "absolute_url": absu,
            })
    # pagination
    start = max(0, int(offset))
    end = start + max(0, int(limit))
    return items[start:end]
'''
# βάλε τα απαραίτητα imports αν λείπουν (μέσα στο αρχείο, αλλά όχι σε try:)
if "from fastapi import Depends" not in s:
    s = s.replace("from fastapi import", "from fastapi import Depends,")
# πρόσθεσε block αν δεν υπάρχει ήδη
if 'def _committed_fallback(' not in s:
    if not s.endswith("\n"): s += "\n"
    s += block

if s != orig:
    p.write_text(s, encoding="utf-8")
    print("✅ /previews/committed: ενεργοποιήθηκε disk-fallback")
else:
    print("ℹ️ Καμία αλλαγή")
PY

# syntax check
python3 -m py_compile "$CAND" && echo "✅ Syntax OK"
echo "ℹ️ Αν δεν τρέχεις με --reload, κάνε restart στο uvicorn."
