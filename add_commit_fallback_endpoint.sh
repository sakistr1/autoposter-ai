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
import sys

path = Path(sys.argv[1])
txt = path.read_text(encoding="utf-8")

# Αν ήδη υπάρχει το endpoint, μην το ξαναπροσθέσεις
if 'router.post("/commit-fallback")' not in txt and 'router.post(\'/commit-fallback\')' not in txt:
    block = r'''

@router.post("/commit-fallback")
def commit_preview_fallback(payload: dict, request=None):
    """
    Fallback commit: παίρνει preview_id, βρίσκει το αρχείο prev_<ID>.(png|jpg|jpeg|webp)
    και γράφει post_<ID>.jpg στο static/generated. Δεν χρησιμοποιεί render-context.
    """
    # Lazy imports για να μην μπλέξουμε με from __future__ στην κορυφή
    from fastapi import HTTPException
    import time, json
    from pathlib import Path as _Path
    try:
        pid = str(payload.get("preview_id", "")).strip()
    except Exception:
        pid = ""
    if not pid.startswith("prev_"):
        raise HTTPException(status_code=400, detail="invalid preview_id")

    gen = _Path("static/generated")
    gen.mkdir(parents=True, exist_ok=True)

    candidates = [
        gen / f"{pid}.png",
        gen / f"{pid}.jpg",
        gen / f"{pid}.jpeg",
        gen / f"{pid}.webp",
    ]
    src = next((p for p in candidates if p.exists()), None)
    if src is None:
        raise HTTPException(status_code=404, detail=f"Preview image not found on disk for id: {pid}")

    post_id = pid[5:]
    dst = gen / f"post_{post_id}.jpg"

    from PIL import Image
    im = Image.open(src)
    if im.mode != "RGB":
        im = im.convert("RGB")
    im.save(dst, "JPEG", quality=92, optimize=True)

    meta = {
        "from_preview": pid,
        "src": f"/generated/{src.name}",
        "dst": f"/generated/{dst.name}",
        "created_at": int(time.time()),
    }
    (gen / f"post_{post_id}.meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")

    url = f"/generated/{dst.name}"
    abs_url = None
    try:
        if request is not None:
            abs_url = (str(request.base_url).rstrip("/") + url)
    except Exception:
        abs_url = None

    return {"ok": True, "id": post_id, "url": url, "absolute_url": abs_url}
'''
    # Βάλε το block στο τέλος του αρχείου
    if not txt.endswith("\n"): txt += "\n"
    txt += block

path.write_text(txt, encoding="utf-8")
print("✅ Προστέθηκε /previews/commit-fallback")
PY

python3 -m py_compile "$FILE" && echo "✅ Syntax OK"
