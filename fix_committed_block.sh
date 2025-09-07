#!/usr/bin/env bash
set -euo pipefail
ROOT="${1:-.}"

# Βρες το previews.py
FILE=$(ls -1 "$ROOT/production_engine/routers/previews.py" "$ROOT/routers/previews.py" 2>/dev/null | head -n1 || true)
[[ -z "${FILE}" ]] && { echo "❌ Δεν βρέθηκε previews.py"; exit 1; }

echo "→ Επεξεργασία: $FILE"
cp -v "$FILE" "$FILE.bak.$(date +%Y%m%d-%H%M%S)"

python3 - "$FILE" <<'PY'
from pathlib import Path
import re, sys
p = Path(sys.argv[1]); s = p.read_text(encoding="utf-8"); orig = s

# 1) Κόψε ό,τι υπάρχει από το πρώτο @router.get("/committed") και κάτω
m = re.search(r'@router\.get\(\s*["\']/committed["\']', s)
if m:
    s = s[:m.start()].rstrip() + "\n"

# 2) Βάλε σίγουρα τα imports Depends, Request
if "from fastapi import Depends" not in s and "from fastapi import Request" not in s:
    # προσπάθησε να κολλήσεις δίπλα σε υπάρχον import
    mimp = re.search(r'from fastapi import[^\n]*\n', s)
    if mimp:
        block = s[mimp.start():mimp.end()]
        if "Depends" not in block:
            block = block.rstrip().rstrip()[:-1]  # drop newline
            block = block.replace("from fastapi import", "from fastapi import Depends, Request,")
        if "Request" not in block:
            block = block.replace("Depends,", "Depends, Request,")
        s = s[:mimp.start()] + block + s[mimp.end():]
    else:
        # αν δεν υπάρχει καθόλου import, πρόσθεσε ένα νέο στην αρχή
        s = 'from fastapi import Depends, Request\n' + s

# 3) Νέος, καθαρός handler (με absolute_url)
block = r'''
@router.get("/committed")
def _committed_fallback(limit: int = 50, offset: int = 0, request: Request = None, user=Depends(get_current_user)):
    from pathlib import Path as _Path
    base = str(request.base_url).rstrip("/") if request else ""
    gen = _Path("static/generated")
    items: list[dict] = []
    if gen.exists():
        posts = sorted(gen.glob("post_*.jpg"), key=lambda x: x.stat().st_mtime, reverse=True)
        for pth in posts:
            stem = pth.stem  # "post_<id>"
            if "_" not in stem:
                continue
            _id = stem.split("_", 1)[1]
            post_rel = f"/generated/post_{_id}.jpg"
            prev_rel = f"/previews/preview/{_id}"
            abs_post = f"{base}{post_rel}" if base else None
            items.append({
                "id": _id,
                "pid": _id,
                "preview_id": f"prev_{_id}",
                "url": post_rel,
                "post_url": post_rel,
                "preview_url": prev_rel,
                "thumb_url": post_rel,
                "absolute_url": abs_post,
            })
    start = max(0, int(offset))
    end = start + max(0, int(limit))
    return items[start:end]
'''
if not s.endswith("\n"):
    s += "\n"
s += block.strip() + "\n"

if s != orig:
    p.write_text(s, encoding="utf-8")
    print("✅ Αντικαταστάθηκε ο /committed με καθαρό block")
else:
    print("ℹ️ Καμία αλλαγή")
PY

# Έλεγχος σύνταξης
python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
echo "ℹ️ Αν δεν τρέχει με --reload, κάνε restart uvicorn."
